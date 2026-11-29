#include "weiss_plugin.h"

void Weiss::Initialize(flutter::BinaryMessenger* messenger)
{
  static Weiss api;
  WeissApi::SetUp(messenger, &api);
}

std::optional<pixez_weiss::FlutterError> Weiss::Start(const std::string&, const std::string&)
{
  return std::nullopt;
}

std::optional<pixez_weiss::FlutterError> Weiss::Stop()
{
  return std::nullopt;
}

std::optional<pixez_weiss::FlutterError> Weiss::Proxy()
{
  return std::nullopt;
}
