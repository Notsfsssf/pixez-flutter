Pod::Spec.new do |s|
  s.name = 'pixez_deep_link'
  s.version = '0.1.0'
  s.summary = 'Native deep link delivery for Pixez.'
  s.homepage = 'https://github.com/Notsfsssf/pixez-flutter'
  s.license = 'GPL-3.0'
  s.author = 'Pixez contributors'
  s.source = { :path => '.' }
  s.source_files = 'pixez_deep_link/Sources/pixez_deep_link/*.swift'
  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.ios.deployment_target = '15.0'
  s.osx.deployment_target = '10.15'
  s.swift_version = '5.0'
end
