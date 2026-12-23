import 'package:flutter/services.dart';

const _singleInstanceChannel = EventChannel('pixez/single_instance');

Stream<String> get singleInstanceArguments =>
    _singleInstanceChannel.receiveBroadcastStream().cast<String>();
