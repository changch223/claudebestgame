# ウィジェット拡張のターゲットを追加する（1回だけ使う）。使い方: ruby tools/project/add-widget.rb ClaudeBestGame.xcodeproj
require 'xcodeproj'
path = ARGV[0]
pr = Xcodeproj::Project.open(path)
app = pr.targets.find { |t| t.name == 'ClaudeBestGame' }
abort 'すでにある' if pr.targets.any? { |t| t.name == 'ClaudeBestGameWidget' }

w = pr.new_target(:app_extension, 'ClaudeBestGameWidget', :ios, '17.0')
w.frameworks_build_phase.files.to_a.each(&:remove_from_project)
grp = pr.new(Xcodeproj::Project::Object::PBXFileSystemSynchronizedRootGroup)
grp.path = 'ClaudeBestGameWidget'; grp.source_tree = '<group>'
pr.main_group.children << grp
w.file_system_synchronized_groups << grp

# アプリ本体のフォルダから、顔と日付の計算だけを共有する
shared = pr.new(Xcodeproj::Project::Object::PBXFileSystemSynchronizedBuildFileExceptionSet)
shared.target = w
shared.membership_exceptions = ['App/DebugFlags.swift', 'Domain/AppLanguage.swift', 'Domain/CaseFile.swift', 'Domain/CaseRule.swift', 'Domain/Claim.swift', 'Domain/FaceSpec.swift', 'Game/DateKey.swift', 'UI/Theme/FaceView.swift']
app.file_system_synchronized_groups.first.exceptions << shared

app_cfg = app.build_configurations.first.build_settings
w.build_configurations.each do |c|
  c.build_settings.clear
  c.build_settings.merge!(
    'CODE_SIGN_STYLE' => 'Automatic', 'DEVELOPMENT_TEAM' => app_cfg['DEVELOPMENT_TEAM'],
    'CURRENT_PROJECT_VERSION' => app_cfg['CURRENT_PROJECT_VERSION'], 'MARKETING_VERSION' => app_cfg['MARKETING_VERSION'],
    'GENERATE_INFOPLIST_FILE' => 'YES', 'INFOPLIST_FILE' => 'ClaudeBestGameWidget-Info.plist',
    'INFOPLIST_KEY_CFBundleDisplayName' => 'ウソつきは誰だ？', 'INFOPLIST_KEY_NSHumanReadableCopyright' => '',
    'IPHONEOS_DEPLOYMENT_TARGET' => '17.0', 'SDKROOT' => 'iphoneos', 'SUPPORTED_PLATFORMS' => 'iphoneos iphonesimulator',
    'TARGETED_DEVICE_FAMILY' => app_cfg['TARGETED_DEVICE_FAMILY'], 'PRODUCT_BUNDLE_IDENTIFIER' => 'CHIA.ClaudeBestGame.Widget',
    'PRODUCT_NAME' => '$(TARGET_NAME)', 'SKIP_INSTALL' => 'YES', 'SWIFT_VERSION' => '5.0', 'SWIFT_EMIT_LOC_STRINGS' => 'NO',
    'SWIFT_DEFAULT_ACTOR_ISOLATION' => 'MainActor', 'SWIFT_APPROACHABLE_CONCURRENCY' => 'YES',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks'])
end
app.add_dependency(w)
embed = app.new_copy_files_build_phase('Embed Foundation Extensions')
embed.symbol_dst_subfolder_spec = :plug_ins
f = embed.add_file_reference(w.product_reference, true)
f.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
f.platform_filter = 'ios'

app.build_configurations.each { |c| c.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'ClaudeBestGame.entitlements' }
pr.save
