#pragma once

#include "messages.g.h"

class Weiss : public pixez_weiss::WeissApi
{
private:
  std::optional<pixez_weiss::FlutterError> Start(const std::string& port,
                                           const std::string& config) override;
  std::optional<pixez_weiss::FlutterError> Stop() override;
  std::optional<pixez_weiss::FlutterError> Proxy() override;

public:
  static void Initialize(flutter::BinaryMessenger* messenger);
};
