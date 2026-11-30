#include "document_plugin.h"

#include <gio/gio.h>
#include <string.h>

#include <algorithm>
#include <vector>

#include "messages.g.h"
#include "settings.h"

std::string Document::savedFolderToken = "SavedFolderToken";
std::string Document::s_pictures_folder = "";
GtkWindow* Document::s_parent_window = nullptr;

std::string Document::GetPicturesFolder() {
  if (!s_pictures_folder.empty() &&
      g_file_test(s_pictures_folder.c_str(), G_FILE_TEST_IS_DIR)) {
    return s_pictures_folder;
  }

  std::string saved = Settings::TryGetValue(savedFolderToken);
  if (!saved.empty() && g_file_test(saved.c_str(), G_FILE_TEST_IS_DIR)) {
    s_pictures_folder = saved;
    return s_pictures_folder;
  }

  const gchar* pictures_base = g_get_user_special_dir(G_USER_DIRECTORY_PICTURES);
  g_autofree gchar* fallback = nullptr;
  if (pictures_base == nullptr || *pictures_base == '\0') {
    fallback = g_build_filename(g_get_home_dir(), "Pictures", nullptr);
    pictures_base = fallback;
  }
  g_autofree gchar* full_path =
      g_build_filename(pictures_base, "PixEz", nullptr);
  g_mkdir_with_parents(full_path, 0755);
  s_pictures_folder = full_path;
  return s_pictures_folder;
}

bool Document::BuildDestinationPath(const std::string& file_name,
                                    std::string& out_path) {
  if (file_name.empty()) return false;

  std::string rel_name = file_name;
  // Convert Windows-style backslashes to forward slashes for Linux filesystem.
  std::replace(rel_name.begin(), rel_name.end(), '\\', '/');

  // Strip leading slashes to avoid g_build_filename discarding base_dir.
  while (!rel_name.empty() && rel_name.front() == '/') {
    rel_name.erase(0, 1);
  }
  if (rel_name.empty()) return false;

  std::string base_dir = GetPicturesFolder();
  g_autofree gchar* full_path =
      g_build_filename(base_dir.c_str(), rel_name.c_str(), nullptr);
  g_autofree gchar* canonical_base =
      g_canonicalize_filename(base_dir.c_str(), nullptr);
  g_autofree gchar* canonical_full =
      g_canonicalize_filename(full_path, nullptr);

  // Check directory traversal boundary. Target must be a descendant of
  // base_dir, excluding base_dir itself or sibling directories with matching
  // prefixes.
  if (!g_str_has_prefix(canonical_full, canonical_base)) {
    return false;
  }

  size_t base_len = strlen(canonical_base);
  if (strcmp(canonical_base, "/") == 0) {
    if (canonical_full[0] != '/' || canonical_full[1] == '\0') {
      return false;
    }
  } else {
    if (canonical_full[base_len] != G_DIR_SEPARATOR ||
        canonical_full[base_len + 1] == '\0') {
      return false;
    }
  }

  out_path = canonical_full;
  return true;
}

bool Document::Save(const uint8_t* data, size_t length,
                    const std::string& full_path) {
  g_autofree gchar* parent_dir = g_path_get_dirname(full_path.c_str());
  g_mkdir_with_parents(parent_dir, 0755);

  g_autoptr(GError) error = nullptr;
  const gchar* content_data =
      (data != nullptr) ? reinterpret_cast<const gchar*>(data) : "";
  gboolean ok =
      g_file_set_contents(full_path.c_str(), content_data, length, &error);
  if (!ok) {
    g_warning("Save failed to write to '%s': %s", full_path.c_str(),
              error ? error->message : "unknown error");
    return false;
  }
  return true;
}

bool Document::SaveFromPath(const std::string& source_path,
                            const std::string& full_path) {
  if (source_path == full_path) {
    return true;
  }
  if (!g_file_test(source_path.c_str(), G_FILE_TEST_IS_REGULAR)) {
    g_warning(
        "SaveFromPath failed: source file does not exist or is not a regular "
        "file: %s",
        source_path.c_str());
    return false;
  }

  g_autofree gchar* parent_dir = g_path_get_dirname(full_path.c_str());
  g_mkdir_with_parents(parent_dir, 0755);

  g_autoptr(GFile) src = g_file_new_for_path(source_path.c_str());
  g_autoptr(GFile) dst = g_file_new_for_path(full_path.c_str());
  g_autoptr(GError) error = nullptr;
  gboolean ok = g_file_copy(src, dst, G_FILE_COPY_OVERWRITE, nullptr, nullptr,
                            nullptr, &error);
  if (!ok) {
    g_warning("SaveFromPath failed to copy from '%s' to '%s': %s",
              source_path.c_str(), full_path.c_str(),
              error ? error->message : "unknown error");
    return false;
  }
  return true;
}

bool Document::OpenSave(const uint8_t* data, size_t length,
                        const std::string& file_name, GtkWindow* window) {
  GtkFileChooserNative* native = gtk_file_chooser_native_new(
      "Save File", window, GTK_FILE_CHOOSER_ACTION_SAVE, "_Save", "_Cancel");
  gtk_file_chooser_set_do_overwrite_confirmation(GTK_FILE_CHOOSER(native),
                                                 TRUE);
  std::string current_dir = GetPicturesFolder();
  gtk_file_chooser_set_current_folder(GTK_FILE_CHOOSER(native),
                                      current_dir.c_str());

  g_autofree gchar* basename = g_path_get_basename(file_name.c_str());
  gtk_file_chooser_set_current_name(GTK_FILE_CHOOSER(native), basename);

  bool success = false;
  gint res = gtk_native_dialog_run(GTK_NATIVE_DIALOG(native));
  if (res == GTK_RESPONSE_ACCEPT) {
    g_autofree gchar* filename =
        gtk_file_chooser_get_filename(GTK_FILE_CHOOSER(native));
    if (filename != nullptr) {
      g_autoptr(GError) error = nullptr;
      const gchar* content_data =
          (data != nullptr) ? reinterpret_cast<const gchar*>(data) : "";
      success = g_file_set_contents(filename, content_data, length, &error);
      if (!success) {
        g_warning("OpenSave failed to write to '%s': %s", filename,
                  error ? error->message : "unknown error");
      }
    }
  }
  g_object_unref(native);
  return success;
}

bool Document::Exist(const std::string& file_name) {
  std::string full_path;
  if (!BuildDestinationPath(file_name, full_path)) {
    return false;
  }
  return g_file_test(full_path.c_str(), G_FILE_TEST_EXISTS);
}

std::string Document::GetPath() { return GetPicturesFolder(); }

std::string Document::ChoiceFolder(GtkWindow* window) {
  GtkFileChooserNative* native = gtk_file_chooser_native_new(
      "Select Folder", window, GTK_FILE_CHOOSER_ACTION_SELECT_FOLDER, "_Select",
      "_Cancel");
  std::string current_dir = GetPicturesFolder();
  gtk_file_chooser_set_current_folder(GTK_FILE_CHOOSER(native),
                                      current_dir.c_str());

  gint res = gtk_native_dialog_run(GTK_NATIVE_DIALOG(native));
  std::string selected_path = current_dir;
  if (res == GTK_RESPONSE_ACCEPT) {
    g_autofree gchar* folder =
        gtk_file_chooser_get_filename(GTK_FILE_CHOOSER(native));
    if (folder != nullptr) {
      selected_path = folder;
      s_pictures_folder = selected_path;
      Settings::SetValue(savedFolderToken, selected_path);
    }
  }
  g_object_unref(native);
  return selected_path;
}

struct SaveTaskData {
  std::vector<uint8_t> data;
  std::string full_path;
};

void Document::SaveTaskThread(GTask* task, gpointer source_object,
                              gpointer task_data, GCancellable* cancellable) {
  auto* d = static_cast<SaveTaskData*>(task_data);
  bool ok = Save(d->data.data(), d->data.size(), d->full_path);
  g_task_return_boolean(task, ok);
}

static void FreeSaveTaskData(gpointer data) {
  delete static_cast<SaveTaskData*>(data);
}

void Document::SaveTaskDone(GObject* source_object, GAsyncResult* res,
                            gpointer user_data) {
  auto* response = PIXEZ_DOCUMENT_DOCUMENT_API_RESPONSE_HANDLE(user_data);
  gboolean ok = g_task_propagate_boolean(G_TASK(res), nullptr);
  pixez_document_document_api_respond_save(response, ok);
  g_object_unref(response);
}

struct SaveFromPathTaskData {
  std::string src_path;
  std::string full_path;
};

void Document::SaveFromPathTaskThread(GTask* task, gpointer source_object,
                                      gpointer task_data,
                                      GCancellable* cancellable) {
  auto* d = static_cast<SaveFromPathTaskData*>(task_data);
  bool ok = SaveFromPath(d->src_path, d->full_path);
  g_task_return_boolean(task, ok);
}

static void FreeSaveFromPathTaskData(gpointer data) {
  delete static_cast<SaveFromPathTaskData*>(data);
}

void Document::SaveFromPathTaskDone(GObject* source_object, GAsyncResult* res,
                                    gpointer user_data) {
  auto* response = PIXEZ_DOCUMENT_DOCUMENT_API_RESPONSE_HANDLE(user_data);
  gboolean ok = g_task_propagate_boolean(G_TASK(res), nullptr);
  pixez_document_document_api_respond_save_from_path(response, ok);
  g_object_unref(response);
}

void Document::Initialize(FlPluginRegistrar* registrar, GtkWindow* window) {
  s_parent_window = window;
  static const PixezDocumentDocumentApiVTable handlers = {
      [](const uint8_t* data, size_t length, const gchar* name, int64_t,
         gboolean, PixezDocumentDocumentApiResponseHandle* response, gpointer) {
        std::string full_path;
        if (!BuildDestinationPath(name, full_path)) {
          pixez_document_document_api_respond_save(response, FALSE);
          return;
        }
        std::vector<uint8_t> buffer;
        if (length > 0) buffer.assign(data, data + length);
        auto* task_data = new SaveTaskData{std::move(buffer), full_path};
        g_autoptr(GTask) task =
            g_task_new(nullptr, nullptr, SaveTaskDone, g_object_ref(response));
        g_task_set_task_data(task, task_data, FreeSaveTaskData);
        g_task_run_in_thread(task, SaveTaskThread);
      },
      [](const gchar* source_path, const gchar* name, int64_t, gboolean,
         PixezDocumentDocumentApiResponseHandle* response, gpointer) {
        std::string full_path;
        if (!BuildDestinationPath(name, full_path)) {
          pixez_document_document_api_respond_save_from_path(response, FALSE);
          return;
        }
        auto* task_data = new SaveFromPathTaskData{source_path, full_path};
        g_autoptr(GTask) task = g_task_new(nullptr, nullptr, SaveFromPathTaskDone,
                                          g_object_ref(response));
        g_task_set_task_data(task, task_data, FreeSaveFromPathTaskData);
        g_task_run_in_thread(task, SaveFromPathTaskThread);
      },
      [](const uint8_t* data, size_t length, const gchar* name,
         PixezDocumentDocumentApiResponseHandle* response, gpointer) {
        pixez_document_document_api_respond_open_save(
            response, OpenSave(data, length, name, s_parent_window));
      },
      [](gpointer) {
        gboolean allowed = TRUE;
        return pixez_document_document_api_permission_status_response_new(&allowed);
      },
      [](PixezDocumentDocumentApiResponseHandle* response, gpointer) {
        gboolean allowed = TRUE;
        pixez_document_document_api_respond_request_permission(response, &allowed);
      },
      [](const gchar* name, int64_t, PixezDocumentDocumentApiResponseHandle* response,
         gpointer) { pixez_document_document_api_respond_exist(response, Exist(name)); },
      [](int64_t, PixezDocumentDocumentApiResponseHandle* response, gpointer) {
        pixez_document_document_api_respond_get_path(response, GetPath().c_str());
      },
      [](int64_t, PixezDocumentDocumentApiResponseHandle* response, gpointer) {
        pixez_document_document_api_respond_choice_folder(
            response, ChoiceFolder(s_parent_window).c_str());
      },
  };
  pixez_document_document_api_set_method_handlers(
      fl_plugin_registrar_get_messenger(registrar), nullptr, &handlers, nullptr,
      nullptr);
}
