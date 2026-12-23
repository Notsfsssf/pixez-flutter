Pod::Spec.new do |s|
  s.name = 'pixez_app_widget'
  s.version = '0.1.0'
  s.summary = 'Home screen widget preferences for Pixez.'
  s.homepage = 'https://github.com/Notsfsssf/pixez-flutter'
  s.license = 'GPL-3.0'
  s.author = 'Pixez contributors'
  s.source = { :path => '.' }
  s.source_files = 'pixez_app_widget/Sources/pixez_app_widget/*.swift'
  s.ios.dependency 'Flutter'
  s.ios.deployment_target = '15.0'
  s.swift_version = '5.0'
end
