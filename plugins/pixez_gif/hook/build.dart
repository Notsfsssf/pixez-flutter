import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final target = input.config.code.targetOS;
    await CBuilder.library(
      name: 'pixez_gif_ffi',
      assetName: 'src/ffi_encoder.dart',
      language: Language.cpp,
      std: 'c++17',
      cppLinkStdLib: target == OS.android ? 'c++_static' : null,
      flags: [if (target == OS.windows) '/EHsc'],
      sources: [
        'native/BaseGifEncoder.cpp',
        'native/BitWritingBlock.cpp',
        'native/GCTGifEncoder.cpp',
        'native/pixez_gif_ffi.cpp',
      ],
      includes: ['native'],
    ).run(input: input, output: output);
  });
}
