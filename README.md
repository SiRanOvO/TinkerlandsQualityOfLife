# 地图自动探索 · Map Auto Explore

简体中文 | [English](README.en.md)

进入世界或切换区域时，自动揭开当前区域的地图迷雾，并把探索进度同步到原版存档。

## 安装

1. 从 [Releases](https://github.com/2686808092/TinkerlandsMapAutoExplore/releases/latest) 下载 `Map_Auto_Explore_1.1.2.zip`。
2. 将 ZIP 原样放入 Tinkerlands 的 `mods` 目录，重启游戏。

## 使用

安装后直接进入世界，无需按键。模组会等待当前地图加载完成。进入洞穴或返回地表时，会分别处理实际到访的区域。

1.1.1 修复了显示地图与保存探索进度不同步的问题。如果同时使用目标重铸，请更新到 Target Reforge 1.0.1。

## 从源码构建

在仓库根目录运行 `python build.py`，生成可安装的 ZIP。

[返回 Tinkerlands 模组主页](https://github.com/2686808092/Tinkerlands-mods)

## 1.1.2 更新与验证

适配独立 Tinkerlands Playtest v46353.45（Steam Build 26971878）的地图探索接口，修复旧保存方法被移除和透明像素 RGB 改变导致的兼容问题。

使用已有世界和角色的副本，与实际安装的其他 Mod 共存验证：进入世界、地表与洞穴切换、图层重建、原生保存及返回主菜单重新加载均通过。另一个独立游戏进程在 Mod 再次探索前读取磁盘保存结果，确认探索记录已保留。8 份地图快照、共 2,880,000 个像素的迷雾透明度检查全部通过。十语言共存检查 85 项通过。原世界、角色、游戏及已安装 Mod 未改变。详见 [验证记录](verification/playtest-26971878.json)。

当前语言加载器缺失语言文件时仍会报错，因此继续保留十个空语言 JSON。
