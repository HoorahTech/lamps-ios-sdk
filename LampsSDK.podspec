#
# Be sure to run `pod lib lint LampsSDK.podspec' to ensure this is a
# valid spec before submitting.
#
# To learn more about a Podspec see https://guides.cocoapods.org/syntax/podspec.html
#

Pod::Spec.new do |s|
  s.name             = 'LampsSDK'
  s.version          = '1.0.6.1'
  s.summary          = 'WebView、Bridge、激励视频与监测上报 SDK'

  s.description      = <<-DESC
  LampsSDK 面向三方 App，提供 WebView 展示与 Bridge 通信、激励视频、CM/PM/XM 监测上报。
  支持源码 / 二进制两种分发；广告 SDK 通过 CSJ / GDT / Noah / Taku Subspec 按需拉取。
                       DESC

  s.homepage         = 'https://github.com/HoorahTech/lamps-ios-sdk'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'yujianchao' => 'yujianchao@hupu.com' }
  s.source           = { :git => 'https://github.com/HoorahTech/lamps-ios-sdk.git', :tag => s.version.to_s }

  s.ios.deployment_target = '12.0'
  s.swift_version = '5.0'
  s.default_subspecs = 'Core'

  # true = LampsSDK/Binary xcframework；false = Classes 源码。切换后宿主需 pod install。
  # 二进制请先执行 ./scripts/build_xcframeworks.sh（会同步到 Binary/）。
  use_binary = false

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'BUILD_LIBRARY_FOR_DISTRIBUTION' => 'YES'
  }

  binary_adapter_xcconfig = {
    'OTHER_LDFLAGS' => '$(inherited) -ObjC'
  }

  s.subspec 'Core' do |ss|
    if use_binary
      ss.vendored_frameworks = 'LampsSDK/Binary/LampsSDK.xcframework'
      # 静态 xcframework 内的资源不会进宿主包，需单独拷 bundle。
      ss.resources = ['LampsSDK/Binary/LampsSDKResources.bundle']
    else
      ss.source_files = [
        'LampsSDK/Classes/Public/**/*.swift',
        'LampsSDK/Classes/Core/**/*.swift',
        'LampsSDK/Classes/Config/**/*.swift',
        'LampsSDK/Classes/Web/**/*.swift',
        'LampsSDK/Classes/Report/**/*.swift',
        'LampsSDK/Classes/Reward/*.swift',
        'LampsSDK/Classes/Adapter/*.swift',
        'LampsSDK/Classes/Utils/**/*.swift'
      ]
      ss.resource_bundles = {
        'LampsSDKResources' => ['LampsSDK/Assets/**/*']
      }
    end
    ss.frameworks = 'Foundation', 'UIKit', 'WebKit', 'AdSupport', 'SystemConfiguration', 'CoreTelephony'
    ss.weak_frameworks = 'AppTrackingTransparency'
    ss.libraries = 'z'
  end

  s.subspec 'CSJAdapter' do |ss|
    ss.dependency 'LampsSDK/Core'
    # 不声明 Ads-CN：供「宿主已本地/其它 Pod 集成穿山甲」场景。
    # 源码模式无条件 import BUAdSDK：宿主须 post_install 挂 FRAMEWORK_SEARCH_PATHS，
    # 或缺配置立刻编译失败；也可改用 CSJ Subspec 由 Lamps 自行拉依赖。
    if use_binary
      ss.vendored_frameworks = 'LampsSDK/Binary/Adapters/LampsCSJAdapter.xcframework'
      ss.pod_target_xcconfig = binary_adapter_xcconfig
    else
      ss.source_files = 'LampsSDK/Classes/CSJAdapter/**/*.{swift,m,h}'
    end
  end

  s.subspec 'GDTAdapter' do |ss|
    ss.dependency 'LampsSDK/Core'
    # 同 CSJAdapter：不声明 GDTMobSDK；源码无条件 import，须宿主挂路径或改用 GDT。
    if use_binary
      ss.vendored_frameworks = 'LampsSDK/Binary/Adapters/LampsGDTAdapter.xcframework'
      ss.pod_target_xcconfig = binary_adapter_xcconfig
    else
      ss.source_files = 'LampsSDK/Classes/GDTAdapter/**/*.{swift,m,h}'
    end
  end

  s.subspec 'NoahAdapter' do |ss|
    ss.dependency 'LampsSDK/Core'
    # 同 CSJAdapter：不声明 Noah；源码无条件 import，须宿主挂路径或改用 Noah。
    if use_binary
      ss.vendored_frameworks = 'LampsSDK/Binary/Adapters/LampsNoahAdapter.xcframework'
      ss.pod_target_xcconfig = binary_adapter_xcconfig
    else
      ss.source_files = 'LampsSDK/Classes/NoahAdapter/**/*.{swift,m,h}'
    end
  end

  s.subspec 'TakuAdapter' do |ss|
    ss.dependency 'LampsSDK/Core'
    # 不声明 AnyThinkiOS：供「宿主已集成 Taku」场景。源码无条件 import AnyThinkSDK。
    if use_binary
      ss.vendored_frameworks = 'LampsSDK/Binary/Adapters/LampsTakuAdapter.xcframework'
      ss.pod_target_xcconfig = binary_adapter_xcconfig
    else
      ss.source_files = 'LampsSDK/Classes/TakuAdapter/**/*.{swift,m,h}'
    end
  end

  # 支付编排。Core 不含支付 Handler / 渠道字符串；打开支付 Adapter 时自动带上本模块。
  s.subspec 'Pay' do |ss|
    ss.dependency 'LampsSDK/Core'
    # Pay 在 +load 以及 Core 的 start / WebView 入口补注册。静态链接时宿主仍需要 -ObjC，避免注册类被裁掉。
    ss.user_target_xcconfig = { 'OTHER_LDFLAGS' => '$(inherited) -ObjC' }
    if use_binary
      ss.vendored_frameworks = 'LampsSDK/Binary/LampsPay.xcframework'
      ss.pod_target_xcconfig = binary_adapter_xcconfig
    else
      ss.source_files = 'LampsSDK/Classes/Pay/**/*.{swift,m,h}'
    end
  end

  # 不声明 AlipaySDK-iOS，避免再拉一份。支付宝 framework 没有 module map，
  # 这里补一份同名 module，源码才能 `import AlipaySDK`。
  # 搜索路径按 CocoaPods 的 AlipaySDK-iOS 布局写；宿主把 SDK 放在别处时要自行改路径。
  # Module 不进 source_files。:path 开发库保留原目录，所以能编过；
  # :git / 版本库会删掉未声明文件，必须 preserve_paths，否则报 No such module 'AlipaySDK'。
  s.subspec 'AlipayAdapter' do |ss|
    ss.dependency 'LampsSDK/Pay'
    if use_binary
      ss.vendored_frameworks = 'LampsSDK/Binary/Adapters/LampsAlipayAdapter.xcframework'
      ss.pod_target_xcconfig = binary_adapter_xcconfig
    else
      ss.source_files = 'LampsSDK/Classes/AlipayAdapter/*.{swift,m,h}'
      ss.preserve_paths = 'LampsSDK/Classes/AlipayAdapter/Module/*'
      ss.pod_target_xcconfig = {
        'SWIFT_INCLUDE_PATHS' => '$(inherited) $(PODS_TARGET_SRCROOT)/LampsSDK/Classes/AlipayAdapter/Module',
        'FRAMEWORK_SEARCH_PATHS' => '$(inherited) "${PODS_ROOT}/AlipaySDK-iOS" "${PODS_XCFRAMEWORKS_BUILD_DIR}/AlipaySDK-iOS"'
      }
    end
  end

  # 不声明微信 SDK，避免再拉一份。虎扑微信 SDK 在 SNS 里，是静态库，没有 module map。
  # 这里补一份同名 module，源码才能 `import WeChatSDK`。
  # 搜索路径按虎扑 SNS 布局写；宿主把 SDK 放在别处时要自行改路径。
  # Module 不进 source_files。:path 开发库保留原目录，所以能编过；
  # :git / 版本库会删掉未声明文件，必须 preserve_paths，否则报 No such module 'WeChatSDK'。
  s.subspec 'WeChatAdapter' do |ss|
    ss.dependency 'LampsSDK/Pay'
    if use_binary
      ss.vendored_frameworks = 'LampsSDK/Binary/Adapters/LampsWeChatAdapter.xcframework'
      ss.pod_target_xcconfig = binary_adapter_xcconfig
    else
      ss.source_files = 'LampsSDK/Classes/WeChatAdapter/*.{swift,m,h}'
      ss.preserve_paths = 'LampsSDK/Classes/WeChatAdapter/Module/*'
      ss.pod_target_xcconfig = {
        'SWIFT_INCLUDE_PATHS' => '$(inherited) $(PODS_TARGET_SRCROOT)/LampsSDK/Classes/WeChatAdapter/Module',
        'HEADER_SEARCH_PATHS' => '$(inherited) "${PODS_ROOT}/SNS/SocialKit/weChat" "${PODS_ROOT}/Headers/Public/SNS"'
      }
    end
  end

  s.subspec 'CSJ' do |ss|
    ss.dependency 'LampsSDK/CSJAdapter'
    ss.dependency 'Ads-CN/BUAdSDK'
  end

  s.subspec 'GDT' do |ss|
    ss.dependency 'LampsSDK/GDTAdapter'
    ss.dependency 'GDTMobSDK'
  end

  # 汇川：自带官方二进制（方案 B），不依赖私有 NoahAdSdks
  s.subspec 'Noah' do |ss|
    ss.dependency 'LampsSDK/NoahAdapter'
    ss.dependency 'AFNetworking'
    ss.dependency 'SDWebImage'
    ss.dependency 'YYModel'
    ss.vendored_frameworks = [
      'LampsSDK/Vendor/Noah/NoahSDK.framework',
      'LampsSDK/Vendor/Noah/Other/*.framework'
    ]
    ss.resources = [
      'LampsSDK/Vendor/Noah/NoahSDK.framework/*.bundle',
      'LampsSDK/Vendor/Noah/Other/**/*.bundle'
    ]
    ss.frameworks = 'CoreTelephony', 'SystemConfiguration', 'WebKit', 'ImageIO', 'Accelerate',
                    'CoreServices', 'AVKit', 'CoreData', 'Security', 'CoreGraphics',
                    'MobileCoreServices', 'MessageUI', 'SafariServices', 'StoreKit',
                    'AVFoundation', 'MediaPlayer', 'JavaScriptCore', 'QuickLook',
                    'CoreMotion', 'CoreMedia', 'CoreLocation', 'MapKit', 'AdSupport'
    ss.weak_frameworks = 'AppTrackingTransparency', 'DeviceCheck'
    ss.libraries = 'c++abi', 'sqlite3', 'c++', 'xml2', 'resolv', 'z'
    ss.pod_target_xcconfig = {
      'OTHER_LDFLAGS' => '$(inherited) -ObjC'
    }
  end

  s.subspec 'Taku' do |ss|
    ss.dependency 'LampsSDK/TakuAdapter'
    ss.dependency 'AnyThinkiOS'
    ss.pod_target_xcconfig = {
      'OTHER_LDFLAGS' => '$(inherited) -ObjC'
    }
  end

  s.subspec 'Ads' do |ss|
    ss.dependency 'LampsSDK/CSJ'
    ss.dependency 'LampsSDK/GDT'
    ss.dependency 'LampsSDK/Noah'
  end

  # DevTools：Lamps 状态页 + 穿山甲 / 优量汇调试依赖；汇川工具已在 NoahSDK 内。
  # 不进入 default_subspecs。
  # 源码请用独立 pod `LampsDevTools`（模块名 LampsDevTools，与二进制 import 一致）。
  # 本 subspec 仅二进制快捷方式：引入 LampsDevTools.xcframework。
  s.subspec 'DevTools' do |ss|
    ss.dependency 'LampsSDK/Core'
    ss.dependency 'GDTDevToolSDK'
    ss.dependency 'Ads-CN/BUAdTestMeasurement'
    if use_binary
      ss.vendored_frameworks = 'LampsSDK/Binary/DevTools/LampsDevTools.xcframework'
      ss.pod_target_xcconfig = {
        'OTHER_LDFLAGS' => '$(inherited) -ObjC'
      }
    end
  end
end
