<p align="center">
  <img src="assets/icon/icon.png" alt="游记" width="150">
</p>

<p align="center">
  <b>游戏通关记录 App：把每一款通关的游戏，写进自己的游戏履历。</b><br>
  3DM / Steam 双源中文搜索自动带出封面与简介，四状态管理、评分白金、统计时间线、
  备份与 Excel 导出——纯本地存储，无账号无上传，国内网络免 Key 直连。
</p>

<p align="center">
  <a href="https://github.com/superxyline/youji/releases/latest"><b>下载安装</b></a> ·
  <a href="#快速开始"><b>快速开始</b></a> ·
  <a href="#功能列表"><b>功能列表</b></a> ·
  <a href="#数据来源"><b>数据来源</b></a> ·
  <a href="#数据与隐私"><b>数据与隐私</b></a> ·
  <a href="#构建"><b>构建</b></a>
</p>

<p align="center">
  <a href="https://github.com/superxyline/youji/releases/latest"><img src="https://img.shields.io/github/v/release/superxyline/youji?color=2196F3&label=%E6%AD%A3%E5%BC%8F%E7%89%88" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white" alt="Flutter 3.47">
  <img src="https://img.shields.io/badge/Android-5.0%2B-3DDC84?logo=android&logoColor=white" alt="Android 5.0+">
  <img src="https://img.shields.io/badge/数据源-3DM%20%7C%20Steam%20%7C%20快懂百科-FF6A00" alt="3DM | Steam | 快懂百科">
  <img src="https://img.shields.io/badge/license-AGPL--3.0-6A62C9" alt="AGPL-3.0 license">
</p>

<table>
  <tr>
    <td width="33%" valign="top">
      <b>双源搜索，自动补全</b><br>
      输入游戏名即可从 3DM（单机/手游）或 Steam 搜出中文结果，选中后自动带出封面、发售日期与简介，主机独占游戏也能记录。
    </td>
    <td width="33%" valign="top">
      <b>履历级记录维度</b><br>
      想玩 / 正在玩 / 已通关 / 已弃坑四状态，五星评分、白金 100% 标记、开始→通关自动算历时天数，同一游戏多周目各自记录。
    </td>
    <td width="33%" valign="top">
      <b>统计与时间线</b><br>
      年度通关数、白金数、平均历时、状态与平台分布；时间线按月回望"那年那月通关了什么"。
    </td>
  </tr>
</table>

<p align="center">
  <a href="preview_image/home.png"><img src="preview_image/home.png" width="320" alt="首页 · 列表视图"></a>
</p>

<p align="center">
  <sub>首页 · 列表视图：状态筛选、搜索历史、卡片/列表切换，简介自动填充</sub>
</p>

## 功能列表

### 记录

| 功能 | 说明 |
| --- | --- |
| 四状态管理 | 想玩 / 正在玩 / 已通关 / 已弃坑，彩色角标 + 首页带数量筛选 |
| 通关日期 | 日期选择器，切到"已通关"自动填今天 |
| 游玩区间 | 开始日期（可选）→ 通关日期，自动算出"历时 X 天" |
| 个人评分 | 五星点选，再点当前星清除 |
| 白金 / 100% | 🏆 标记，卡片、时间线、Excel 同步展示 |
| 多周目 | 同一游戏可添加多条记录，各自独立统计 |
| 游戏简介 | 自动填充（快懂百科优先），可手动修改 |
| 备注 | 自由文本，记录二周目、达成条件等 |

### 搜索与封面

| 功能 | 说明 |
| --- | --- |
| 3DM 单机源 | 玩家惯用中文命名 + 现成平台字段，覆盖 Steam 搜不到的主机独占 |
| 3DM 手游源 | 手游也能记 |
| Steam 源 | 官方中文结果，选中后自动拉高清封面与发售日期 |
| 手动填写 | 完全自定义，不依赖任何数据源 |
| 本地相册封面 | 相册选图拷贝进应用私有目录，不怕原图被清理 |
| 图片链接封面 | 任意网站复制的图片 URL 直接当封面 |
| 封面失效重搜 | 封面挂了显示占位，一键按原名重搜匹配 |

### 统计与浏览

| 功能 | 说明 |
| --- | --- |
| 统计页 | 年份筛选、通关款数 / 白金数 / 平均历时、状态分布、平台分布 Top5 |
| 时间线 | 按月分组倒序，白金 🏆 与评分 ⭐ 内联展示 |
| 双视图 | 卡片网格 / 信息列表一键切换（带封面 + 简介），选择持久化 |
| 排序 | 智能排序（状态优先）/ 通关时间 / 名称，下拉选择 |
| 搜索历史 | 最近 10 个搜索词快速重搜 |

### 数据

| 功能 | 说明 |
| --- | --- |
| 备份导出 | JSON 一键导出并唤起系统分享 |
| 备份导入 | 选文件按"新者胜"合并，新增 / 更新 / 跳过逐条统计 |
| Excel 导出 | 美化样式（标题行、斑马纹、状态着色、金色★），按当前筛选与排序结果生成 |

## 数据来源

| 来源 | 用途 | 说明 |
| --- | --- | --- |
| [Steam 商店](https://store.steampowered.com) | 搜索 / 详情 / 官方中文简介 | 公开接口免 Key；解析搜索结果页，`category1=998` 仅游戏类目，每页 50 条 |
| [3DM](https://www.3dmgame.com) | 单机 / 手游搜索、发售日期 | 站内搜索结果页解析，玩家惯用中文命名 |
| [快懂百科](https://www.baike.com) | 游戏简介 | 词条直拼抓取，纯官方介绍无平台推广；抓不到时回退 Steam / 3DM 自带简介 |

以上均为国内网络免 Key 直连，无需代理。

## 数据与隐私

- **纯本地存储**：所有记录保存在设备本地（shared_preferences，JSON 数组），无账号体系、无云端上传、无统计埋点。
- **封面自持**：网络封面仅存 URL；相册选图拷贝进应用私有目录，不引用相册原图。
- **备份自主**：导出 JSON / Excel 由你通过系统分享面板自选去向，导入按"新者胜"合并，不会静默覆盖。

## 快速开始

从下方链接下载对应架构 APK，安装即可使用，无需任何配置：

| 架构 | 设备 | 下载 |
| --- | --- | --- |
| `arm64-v8a` | 现代手机 / 平板（推荐） | [youji-v0.0.1-arm64.apk](https://cdn.jsdelivr.net/gh/superxyline/youji@release-assets/youji-v0.0.1-arm64.apk) |
| `armeabi-v7a` | 老设备 32 位 | [youji-v0.0.1-armv7.apk](https://cdn.jsdelivr.net/gh/superxyline/youji@release-assets/youji-v0.0.1-armv7.apk) |
| `x86_64` | 模拟器 / x86 平板 | 超 CDN 单文件限制，请自行构建 |

> APK 托管于 jsDelivr CDN（`release-assets` 分支），国内直连可下载。

也可以自行构建：

```bash
# 构建 arm64 release APK
flutter build apk --release --split-per-abi --target-platform android-arm64
```

## 构建

| 要求 | 版本 |
| --- | --- |
| Flutter | 3.47.0（Dart 3.13） |
| Android Gradle Plugin | 9.1.0（仓库已内置阿里云镜像配置） |
| JDK | 随 Android Studio / Gradle 9.3.1 |

## 许可证

[AGPL-3.0](LICENSE)
