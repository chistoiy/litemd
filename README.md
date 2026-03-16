# 轻写 Markdown (LiteMD)

## 项目概述

轻写 Markdown 是一款安卓端离线优先的全功能 Markdown 编辑器，聚焦「轻量高效、稳定可靠、灵活适配」核心定位，为职场人士、内容创作者、学生群体提供一站式移动端 Markdown 编辑与管理解决方案。

## 核心定位

- **产品名称**：轻写 Markdown (LiteMD)
- **定位**：安卓端离线优先全功能 Markdown 编辑器
- **核心价值**：轻量高效、稳定可靠、灵活适配
- **目标用户**：职场人士、内容创作者、学生群体

## 技术栈

### 基础架构
- **开发框架**：Flutter 3.10.0+
- **Android SDK**：26+ (Android 8.0-14.0)
- **编译工具**：Gradle 8.0+
- **开发语言**：Dart + Kotlin

### 存储架构
- **本地文件访问**：安卓 SAF 框架（适配分区存储）
- **配置与状态**：SharedPreferences + SQLite 数据库
- **缓存管理**：本地文件系统

### 编辑内核
- **Markdown 解析**：flutter_markdown + markdown_widget
- **扩展语法支持**：Mermaid、LaTeX
- **实时渲染**：WebView + 自定义渲染引擎

### 同步协议
- **协议**：WebDAV
- **加密**：HTTPS 加密传输
- **特性**：增量同步、断点续传、冲突处理

### 插件体系
- **运行环境**：JS 引擎 + 沙箱机制
- **开发语言**：JavaScript
- **安全机制**：权限隔离、资源限制

## 项目结构

```
LiteMD/
├── android/                          # Android 原生代码
│   ├── app/
│   │   ├── src/
│   │   │   ├── main/
│   │   │   │   ├── java/com/lightwrite/markdown/
│   │   │   │   │   ├── core/              # 核心模块
│   │   │   │   ├── storage/         # SAF 文件访问
│   │   │   │   ├── sync/            # WebDAV 同步
│   │   │   │   ├── editor/          # Markdown 编辑
│   │   │   │   ├── plugin/          # 插件系统
│   │   │   │   └── crash/           # 崩溃恢复
│   │   │   ├── res/               # 资源文件
│   │   │   │   ├── values/
│   │   │   │   │   ├── strings.xml
│   │   │   │   │   ├── colors.xml
│   │   │   │   │   └── styles.xml
│   │   │   │   └── xml/
│   │   │   │       └── file_paths.xml
│   │   │   └── AndroidManifest.xml
│   │   └── build.gradle.kts
│   └── build.gradle.kts
├── lib/                             # Flutter 代码
│   ├── main.dart                    # 应用入口
│   ├── core/                        # 核心模块
│   │   ├── app_config.dart           # 应用配置
│   │   └── theme_manager.dart       # 主题管理
│   ├── providers/                   # 状态管理
│   │   ├── app_provider.dart         # 应用状态
│   │   ├── file_provider.dart        # 文件状态
│   │   ├── tab_provider.dart         # 页签状态
│   │   └── settings_provider.dart    # 设置状态
│   ├── screens/                     # 界面
│   │   ├── splash_screen.dart        # 启动画面
│   │   └── home_screen.dart         # 主界面
│   └── widgets/                     # 组件
│       ├── sidebar.dart              # 侧边栏
│       ├── tab_bar.dart             # 页签栏
│       ├── editor_area.dart         # 编辑区域
│       └── toolbar.dart             # 工具栏
├── pubspec.yaml                     # 依赖配置
├── README.md                        # 项目说明
└── 轻写Markdown安卓版需求文档.md    # 需求文档
```

## 核心功能模块

### 1. 基础框架模块
- APP 启动与初始化
- 全局配置管理
- 崩溃恢复与自动缓存

### 2. 文件与仓库管理模块
- 本地文件夹导入与授权
- 多格式文件支持
- 文件夹与文件操作
- 回收站功能
- 多仓库管理

### 3. 侧边栏导航模块
- 侧边栏基础展示与操作
- 收藏与最近文件列表
- 标签筛选与全局搜索

### 4. 多页签管理模块
- 多页签并发编辑
- 页签状态持久化
- 页签操作与排序

### 5. 编辑核心模块
- 全语法编辑与实时预览
- 编辑辅助功能
- 历史记录与差异对比
- 图片插入与主题适配

### 6. WebDAV 同步模块
- 同步服务配置
- 增量同步与断点续传
- 冲突处理与同步日志

### 7. 标签与元数据管理模块
- 标签创建与关联
- Front Matter 解析与编辑

### 8. 备份与导出模块
- 全量备份与恢复
- 多格式导出

### 9. 系统能力适配模块
- 系统文件关联与分享
- 主题与显示适配
- 输入设备适配

### 10. 插件扩展模块
- 轻量级插件体系
- 插件管理界面

### 11. 设置中心模块
- 全功能配置开关
- 配置备份与导入
- 帮助与反馈及版本管理

## 开发里程碑

### 阶段 1 (T+7天)
- 完成基础框架、文件管理、编辑核心 P0 模块

### 阶段 2 (T+14天)
- 完成 WebDAV 同步、备份导出、系统适配 P0/P1 模块

### 阶段 3 (T+21天)
- 完成标签管理、插件扩展、设置中心 P1/P2 模块

### 阶段 4 (T+28天)
- 测试优化 + 正式发布

## 性能要求

- **启动性能**: 中端机型冷启动 ≤2秒，热启动 ≤0.5秒
- **编辑性能**: 10个页签以内编辑切换无卡顿（帧率≥60fps）
- **同步性能**: 10个文件（10MB）增量同步 ≤10秒
- **内存占用**: 后台 ≤50MB，前台编辑 ≤200MB
- **电池消耗**: 连续编辑1小时 ≤15%

## 兼容性要求

- **系统版本**: Android 8.0 (SDK 26) - Android 14.0
- **设备类型**: 手机（4.7-6.7英寸）、平板（7-12.9英寸）、折叠屏
- **文件格式**: .md、.markdown、.mdown、.mkd、.mdx、.txt
- **编码支持**: UTF-8、GBK、GB2312、UTF-16

## 安全性要求

- **数据安全**: 本地存储 + HTTPS 加密传输
- **权限安全**: 仅申请必要权限，明确说明用途
- **内容安全**: 自动缓存 + 崩溃恢复 + 回收站
- **插件安全**: 沙箱隔离 + 权限控制

## 快速开始

### 安装依赖
```bash
flutter pub get
```

### 运行应用
```bash
flutter run
```

### 构建发布版
```bash
flutter build apk --release
```

## 许可证

[待定]

## 联系方式

[待定]
