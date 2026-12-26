/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'dart:async';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/er/fetcher.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/task_persist.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/store/save_store.dart';

class JobPage extends ConsumerStatefulWidget {
  @override
  ConsumerState<JobPage> createState() => _JobPageState();
}

class _JobPageState extends ConsumerState<JobPage>
    with SingleTickerProviderStateMixin {
  Fetcher get fetcher => ref.read(fetcherProvider);

  List<TaskPersist> _list = [];
  TaskPersistProvider taskPersistProvider = TaskPersistProvider();
  Timer? _timer;
  late AnimationController rotationController;
  ScrollController _scrollController = ScrollController();
  bool _itemSimple = true;
  int STATUS_ALL = 10;

  @override
  void initState() {
    rotationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _scrollController.addListener(() async {
      if (_scrollController.hasClients) {
        if (_scrollController.offset >=
            _scrollController.position.maxScrollExtent) {
          await _next();
        }
      }
    });
    super.initState();
    initMethod();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    rotationController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  initMethod() async {
    await taskPersistProvider.open();
    if (!mounted) return;
    _refresh();
    // initMethod also runs after every menu action; keep a single timer.
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: 1), (time) {
      _fetchLocal();
    });
  }

  _fetchLocal() async {
    if (mounted) {
      setState(() {
        if (currentIndex == 1) {
          _list = fetcher.queue
              .where((element) => fetcher.urlPool.contains(element.url))
              .map(
                (e) => TaskPersist(
                  userName: e.illusts?.user.name ?? "",
                  title: e.illusts?.title ?? "",
                  url: e.url ?? "",
                  userId: e.illusts?.user.id ?? 0,
                  illustId: e.illusts?.id ?? 0,
                  fileName: e.fileName ?? "",
                  status: 1,
                ),
              )
              .toList();
        }
      });
    }
  }

  _refresh() async {
    _page = 0;
    _endOfPage = false;
    final results = await taskPersistProvider.getDownloadTask(
      _page,
      toTaskStatus(currentIndex),
      asc,
    );
    if (mounted) {
      setState(() {
        _list = results;
      });
    }
  }

  _reQueryFilter() async {
    final results = await taskPersistProvider.getDownloadTask(
      _page,
      toTaskStatus(currentIndex),
      asc,
    );
    if (mounted) {
      setState(() {
        _list = results;
      });
    }
  }

  bool _nextLoading = false;
  bool _endOfPage = false;

  _next() async {
    if (_nextLoading || _endOfPage) return;
    _nextLoading = true;
    _page++;
    final results = await taskPersistProvider.getDownloadTask(
      _page,
      toTaskStatus(currentIndex),
      asc,
    );
    _endOfPage = results.length < 16;
    _nextLoading = false;
    if (mounted) {
      setState(() {
        _list += results;
      });
    }
  }

  int toTaskStatus(int index) {
    switch (index) {
      case 1:
        return 1;
      case 2:
        return 2;
      case 3:
        return 3;
      default:
        return STATUS_ALL;
    }
  }

  String toMessage(int i) {
    switch (i) {
      case 0:
        return "seed";
      case 1:
        return I18n.of(context).running;
      case 2:
        return I18n.of(context).complete;
      case 3:
        return I18n.of(context).failed;
      default:
        return "seed";
    }
  }

  Widget _buildStatusWidget(int i) {
    switch (i) {
      case 0:
        return Text(
          "seed",
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 12),
        );
      case 1:
        return Text(
          I18n.of(context).running,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 12),
        );
      case 2:
        return Icon(Icons.check_circle, color: Colors.green, size: 16);
      case 3:
        return Icon(Icons.error, size: 16);
      default:
        return Text(
          "seed",
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 16),
        );
    }
  }

  bool asc = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: Text(I18n.of(context).task_progress),
        actions: [
          IconButton(
            onPressed: () {
              setState(() {
                _itemSimple = !_itemSimple;
              });
            },
            icon: (_itemSimple ? Icon(Icons.hide_image) : Icon(Icons.image)),
          ),
          RotationTransition(
            turns: Tween(begin: 0.0, end: 0.5).animate(rotationController),
            child: IconButton(
              onPressed: () {
                if (asc)
                  rotationController.forward();
                else
                  rotationController.reverse();
                setState(() {
                  asc = !asc;
                });
                _reQueryFilter();
              },
              icon: Icon(Icons.sort),
            ),
          ),
          buildIconButton(context),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTopChip(),
            if (fetcher.paused)
              ListTile(
                dense: true,
                leading: Icon(Icons.pause),
                title: Text(I18n.of(context).paused),
                trailing: IconButton(
                  tooltip: I18n.of(context).resume_all_tasks,
                  onPressed: _togglePause,
                  icon: Icon(Icons.play_arrow),
                ),
              ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  IconButton buildIconButton(BuildContext context) {
    return IconButton(
      icon: Icon(Icons.more_vert),
      onPressed: () async {
        await showModalBottomSheet(
          context: context,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16.0)),
          ),
          builder: (_) {
            return SafeArea(
              child: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    ListTile(
                      title: Text(
                        fetcher.paused
                            ? I18n.of(context).resume_all_tasks
                            : I18n.of(context).pause_all_tasks,
                      ),
                      onTap: () {
                        _togglePause();
                        Navigator.of(context).pop();
                      },
                    ),
                    ListTile(
                      title: Text(I18n.of(context).retry_failed_tasks),
                      onTap: () async {
                        final results = await taskPersistProvider
                            .getAllAccount();
                        results.forEach((element) {
                          if (element.status == 3) {
                            _retryJob(element);
                          }
                        });
                        Navigator.of(context).pop();
                      },
                    ),
                    ListTile(
                      title: Text(I18n.of(context).retry_seed_task),
                      onTap: () async {
                        final results = await taskPersistProvider
                            .getAllAccount();
                        results.forEach((element) {
                          if (element.status == 0) {
                            _retryJob(element);
                          }
                        });
                        Navigator.of(context).pop();
                      },
                    ),
                    ListTile(
                      title: Text(I18n.of(context).clear_completed_tasks),
                      onTap: () async {
                        final results = await taskPersistProvider
                            .getAllAccount();
                        results.forEach((element) {
                          if (element.status == 2) {
                            _deleteJob(element);
                          }
                        });
                        Navigator.of(context).pop();
                      },
                    ),
                    ListTile(
                      title: Text(I18n.of(context).delete_all_tasks),
                      onTap: () {
                        Navigator.of(context).pop();
                        _confirmDeleteAll();
                      },
                    ),
                  ],
                  mainAxisSize: MainAxisSize.min,
                ),
              ),
            );
          },
        );
        initMethod();
      },
    );
  }

  int currentIndex = 0;
  int _page = 0;

  Widget _buildTopChip() {
    return Padding(
      padding: const EdgeInsets.only(left: 16.0),
      child: SortGroup(
        children: [
          I18n.of(context).all,
          I18n.of(context).running,
          I18n.of(context).complete,
          I18n.of(context).failed,
        ],
        onChange: (index) {
          _scrollController.jumpTo(0);
          setState(() {
            this.currentIndex = index;
            if (currentIndex == 1) {
              _list = fetcher.queue
                  .where((element) => fetcher.urlPool.contains(element.url))
                  .map(
                    (e) => TaskPersist(
                      userName: e.illusts?.user.name ?? "",
                      title: e.illusts?.title ?? "",
                      url: e.url ?? "",
                      userId: e.illusts?.user.id ?? 0,
                      illustId: e.illusts?.id ?? 0,
                      fileName: e.fileName ?? "",
                      status: 1,
                    ),
                  )
                  .toList();
            } else {
              _refresh();
            }
          });
        },
      ),
    );
  }

  Widget _body() {
    final trueList = asc ? _list.reversed.toList() : _list;
    return ListView.builder(
      controller: _scrollController,
      itemBuilder: (context, index) {
        if (trueList.isEmpty)
          return Container(
            height: MediaQuery.of(context).size.width,
            child: Center(
              child: Text(
                "[ ]",
                style: Theme.of(context).textTheme.bodyMedium!
                    .copyWith(fontSize: 24),
              ),
            ),
          );
        return _buildItem(trueList[index], index);
      },
      itemCount: (trueList.isEmpty) ? 1 : trueList.length,
    );
  }

  Widget _buildItem(TaskPersist taskPersist, int index) {
    JobEntity? jobEntity = fetcher.jobMaps[taskPersist.url];
    final refreshColor = fetcher.urlPool.contains(taskPersist.url)
        ? Theme.of(context).disabledColor
        : null;
    if (currentIndex != 0) {
      if ((jobEntity?.status ?? taskPersist.status) != currentIndex)
        return Visibility(child: Container(height: 0), visible: false);
    }
    return Card(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      child: InkWell(
        onTap: () {
          Leader.push(context, IllustLightingPage(id: taskPersist.illustId));
        },
        child: Stack(
          children: [
            Row(
              children: [
                (!_itemSimple)
                    ? Container(
                        child: Stack(
                          children: [
                            Container(
                              height: 100,
                              width: 100,
                              child: PixivImage(
                                taskPersist.medium ?? taskPersist.url,
                                fit: BoxFit.cover,
                                height: 100,
                                width: 100,
                              ),
                            ),
                            (jobEntity != null && jobEntity.status != 2)
                                ? Container(
                                    height: 100,
                                    width: 100,
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        value:
                                            ((jobEntity.min ?? 0.0) /
                                                    ((jobEntity.max ?? 0.0)))
                                                .toDouble(),
                                        backgroundColor: Colors.grey[200],
                                      ),
                                    ),
                                  )
                                : Container(height: 100, width: 100),
                          ],
                        ),
                        width: 100,
                        height: 100,
                      )
                    : Container(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Text(
                                taskPersist.title,
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            ),
                          ),
                          if (_itemSimple) ...[
                            InkWell(
                              onTap: () {
                                _retryJob(taskPersist);
                              },
                              child: Icon(Icons.refresh, color: refreshColor),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: InkWell(
                                onTap: () {
                                  _confirmDelete(taskPersist);
                                },
                                child: Icon(Icons.delete),
                              ),
                            ),
                          ],
                          Padding(
                            padding: const EdgeInsets.only(right: 16.0),
                            child: _buildStatusWidget(
                              jobEntity?.status ?? taskPersist.status,
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Text(
                          taskPersist.userName,
                          style: Theme.of(context).textTheme.bodyLarge!
                              .copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                fontSize: 12,
                              ),
                        ),
                      ),
                      (!_itemSimple)
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              mainAxisSize: MainAxisSize.max,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(" "),
                                Row(
                                  children: [
                                    IconButton(
                                      onPressed: () {
                                        _retryJob(taskPersist);
                                      },
                                      icon: Icon(
                                        Icons.refresh,
                                        color: refreshColor,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () {
                                        _confirmDelete(taskPersist);
                                      },
                                      icon: Icon(Icons.delete),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : Container(height: 10),
                    ],
                  ),
                ),
              ],
            ),
            (jobEntity != null && jobEntity.status != 2)
                ? Positioned(
                    left: 0.0,
                    right: 0.0,
                    bottom: 0.0,
                    child: LinearProgressIndicator(
                      value: ((jobEntity.min ?? 0.0) / ((jobEntity.max ?? 0.0)))
                          .toDouble(),
                      backgroundColor: Colors.grey[200],
                    ),
                  )
                : Container(),
          ],
        ),
      ),
    );
  }

  void _togglePause() {
    setState(() {
      fetcher.paused ? fetcher.resume() : fetcher.pause();
    });
  }

  Future<bool?> _askDelete(String title) {
    var deleteFiles = false;
    return showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: Platform.isIOS || Platform.isAndroid
              ? CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(I18n.of(context).delete_saved_images),
                  value: deleteFiles,
                  onChanged: (value) {
                    setDialogState(() => deleteFiles = value ?? false);
                  },
                )
              : Text(I18n.of(context).delete_all_tasks_hint),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(I18n.of(context).cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(deleteFiles),
              child: Text(I18n.of(context).delete),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _deleteFiles(Fetcher fetcher, List<TaskPersist> tasks) async {
    final message = I18n.of(context).some_images_not_deleted;
    try {
      if (!await fetcher.deleteSavedFiles(tasks)) {
        BotToast.showText(text: message);
      }
      return true;
    } on PlatformException catch (e) {
      if (e.code != 'cancelled') BotToast.showText(text: message);
      return false;
    }
  }

  Future<void> _confirmDeleteAll() async {
    final fetcher = this.fetcher;
    final tasks = await taskPersistProvider.getAllAccount();
    if (!mounted) return;
    final deleteFiles = await _askDelete(I18n.of(context).delete_all_tasks);
    if (deleteFiles == null || !mounted) return;
    if (deleteFiles && !await _deleteFiles(fetcher, tasks)) return;
    await fetcher.deleteAll();
    if (mounted) _refresh();
  }

  Future<void> _confirmDelete(TaskPersist persist) async {
    final fetcher = this.fetcher;
    final status = fetcher.jobMaps[persist.url]?.status ?? persist.status;
    if ((Platform.isIOS || Platform.isAndroid) && status == 2) {
      final deleteFiles = await _askDelete(persist.title);
      if (deleteFiles == null || !mounted) return;
      if (deleteFiles && !await _deleteFiles(fetcher, [persist])) return;
      if (!mounted) return;
    }
    await _deleteJob(persist);
  }

  Future _deleteJob(TaskPersist persist) async {
    // Read before awaiting: ref is unusable once the page is closed.
    final fetcher = this.fetcher;
    // Rows on the running tab come from the queue and have no database id.
    final id =
        persist.id ?? (await taskPersistProvider.getAccount(persist.url))?.id;
    if (id != null) await taskPersistProvider.remove(id);
    fetcher.jobMaps.remove(persist.url);
    fetcher.queue.removeWhere((element) => element.url == persist.url);
    if (!mounted) return;
    setState(() {
      _list.removeWhere((element) => element.url == persist.url);
    });
  }

  Future _retryJob(TaskPersist persist) async {
    final fetcher = this.fetcher;
    // Already downloading; the button is greyed out.
    if (persist.id == null || fetcher.urlPool.contains(persist.url)) return;
    fetcher.jobMaps.remove(persist.url);
    fetcher.queue.removeWhere((element) => element.url == persist.url);
    // Update in place so the task is never missing from the database.
    await taskPersistProvider.update(persist..status = 0);
    await fetcher.save(persist.url, persist.toIllusts(), persist.fileName);
    if (mounted) _refresh();
  }
}
