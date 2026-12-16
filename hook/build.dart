import 'package:hooks/hooks.dart';
import 'package:native_toolchain_rust/native_toolchain_rust.dart';

/// Builds the document readers in `rust/` and bundles their shared native
/// asset. Requires rustup on the build machine;
/// the toolchain version comes from `rust/rust-toolchain.toml`.
void main(List<String> args) async {
  await build(args, (input, output) async {
    await const RustBuilder(
      assetName: 'features/documents/data/djvu/djvu_bindings.dart',
    ).run(input: input, output: output);
  });
}
