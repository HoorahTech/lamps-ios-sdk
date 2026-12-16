Pod::Spec.new do |s|
  s.name             = 'LampsTakuAdapter'
  s.version          = '1.0.5.1'
  s.summary          = 'LampsSDK Taku 激励 Adapter（独立模块，供 xcframework 出包）'
  s.homepage         = 'http://gitlab.hupu.com/HPBase/lamps-ios-sdk'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'yujianchao' => 'yujianchao@hupu.com' }
  s.source           = { :git => 'git@gitlab.hupu.com:HPBase/lamps-ios-sdk.git', :tag => s.version.to_s }

  s.ios.deployment_target = '12.0'
  s.swift_version = '5.0'
  s.static_framework = true

  s.dependency 'LampsSDK/Core', s.version.to_s
  s.dependency 'AnyThinkiOS'

  s.source_files = 'LampsSDK/Classes/TakuAdapter/**/*.{swift,m,h}'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'BUILD_LIBRARY_FOR_DISTRIBUTION' => 'YES',
    'SWIFT_ACTIVE_COMPILATION_CONDITIONS' => '$(inherited) LampsADAPTER_SEPARATE_MODULE',
    'OTHER_LDFLAGS' => '$(inherited) -ObjC'
  }
end
