Pod::Spec.new do |s|
  s.name             = 'LampsWeChatAdapter'
  s.version          = '1.0.6.1'
  s.summary          = 'LampsSDK 微信支付 Adapter（独立模块，供 xcframework 出包）'
  s.homepage         = 'http://gitlab.hupu.com/HPBase/lamps-ios-sdk'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'yujianchao' => 'yujianchao@hupu.com' }
  s.source           = { :git => 'git@gitlab.hupu.com:HPBase/lamps-ios-sdk.git', :tag => s.version.to_s }

  s.ios.deployment_target = '12.0'
  s.swift_version = '5.0'
  s.static_framework = true

  s.dependency 'LampsSDK/Core', s.version.to_s
  # 仅出包编译期可见。不要打进 Adapter xcframework。
  # 宿主集成用 LampsSDK/WeChatAdapter，那个 subspec 不依赖微信 SDK。
  # WechatOpenSDK 的 .a 包排除了模拟器 arm64，出包改用官方 XCFramework。
  s.dependency 'WechatOpenSDK-XCFramework'

  s.source_files = 'LampsSDK/Classes/WeChatAdapter/*.{swift,m,h}'
  # 同 LampsSDK/WeChatAdapter：:git 安装会清掉未声明的 Module，须保留才能 import WeChatSDK。
  s.preserve_paths = 'LampsSDK/Classes/WeChatAdapter/Module/*'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'BUILD_LIBRARY_FOR_DISTRIBUTION' => 'YES',
    'SWIFT_ACTIVE_COMPILATION_CONDITIONS' => '$(inherited) LampsADAPTER_SEPARATE_MODULE',
    # 虎扑 SNS 的微信静态库没有 module map；出包用官方 XCFramework 时 umbrella 走 WechatOpenSDK 头文件。
    'SWIFT_INCLUDE_PATHS' => '$(inherited) $(PODS_TARGET_SRCROOT)/LampsSDK/Classes/WeChatAdapter/Module',
    'FRAMEWORK_SEARCH_PATHS' => '$(inherited) "${PODS_ROOT}/WechatOpenSDK-XCFramework" "${PODS_XCFRAMEWORKS_BUILD_DIR}/WechatOpenSDK-XCFramework"',
    'HEADER_SEARCH_PATHS' => '$(inherited) "${PODS_ROOT}/WechatOpenSDK-XCFramework/WechatOpenSDK.xcframework/ios-arm64/WechatOpenSDK.framework/Headers" "${PODS_XCFRAMEWORKS_BUILD_DIR}/WechatOpenSDK-XCFramework/WechatOpenSDK.framework/Headers"'
  }
end
