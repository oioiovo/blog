---
slug: android-beginner-guide
title: "Android 新手指南"
summary: "1. git环境配置"
date: 2023-12-25
tags: [Android]
dir: android/framework
---
## 下载

1. git环境配置

sudo apt-get install  git

git config --global user.name YourName

git config --global user.email you@example.com

2. repo工具下载并配置环境变量、镜像

mkdir ~/bin  
PATH=~/bin:$PATH

curl https://mirrors.tuna.tsinghua.edu.cn/git/git-repo -o ~/bin/repo

chmod a+x ~/bin/repo

repo的运行过程中会尝试访问官方的git源更新自己，如果想使用tuna的镜像源进行更新，可以将如下内容复制到你的~/.bashrc里

export REPO_URL='https://mirrors.tuna.tsinghua.edu.cn/git/git-repo'

3. 拉取Android 13源码

repo init -u https://mirrors.tuna.tsinghua.edu.cn/git/AOSP/platform/manifest -b android-13.0.0_r43

4. 同步源码

repo sync

## 编译

编译前需要先下载相关的依赖

sudo apt install unzip zip libssl-dev libffi-dev gnupg flex bison gperf build-essential  curl zlib1g-dev gcc-multilib g++-multilib libc6-dev-i386 lib32ncurses5-dev x11proto-core-dev libx11-dev libz-dev ccache libgl1-mesa-dev libxml2-utils xsltproc

sudo apt-get install openjdk-8-jdk

依次执行下列命令

source build/envsetup.sh

lunch sdk_pc_x86_64_userdebug

make -j6

## 运行

### Ubuntu 系统（图形终端）

在Linux上，可以直接通过`emulator`命令运行

### Windows + wsl

Windows运行比较复杂，要借助SDK中的emulator来启动。或者直接买个Pixel刷机吧

1. 首先在Android Studio中创建一个对应Android版本的模拟器
2. 然后在你SDK路径中找到system-images这个目录
3. 将你的编译产物，替换到system-images对应的模拟器镜像中。需要替换下列文件

advancedFeatures.ini  
build.prop （system/build.prop）  
encryptionkey.img  
kernel-ranchu  
ramdisk.img  
system.img

VerifiedBootParams.textproto

注意对于sytem.img，实际上是需要的带-qemu后缀的镜像。在copy过去后，去掉-qemu后缀即可

## Android Studio索引生成

source build/envsetup.sh  
mmm development/tools/idegen/  
./development/tools/idegen/idegen.sh

## 常用命令

- m ：等同于 make ，进行一次完整编译。
- mm：在当前目录下编译所有模块，但不包括依赖项。
- mmm [目录]：编译指定目录下的所有模块，但不包括依赖项。只编译指定模块：mmm [dir/:target1,target2]
- mma：在当前目录下编译所有模块，包括依赖项。
- mmma [目录]：编译指定目录下的所有模块，包括依赖项。
- make clean：删除整个 out/ 目录。
- make clobber：用于清除编译缓存。
- make snod：当重新编译部分模块完成后，快速生成img文件。
- cgrep：对C/C++文件执行 grep (只搜寻C/C++文件类型，也包括.h类型)。
- jgrep：只对Java文件执行 grep (只搜寻Java文件类型)。
- resgrep：只匹配 /res 目录下的 xml 文件。
- sepgrep：只查找sepolicy文件。
- repo init：在当前目录下初始化Repo，生成 .repo 目录，其中会包含一个 manifest.xml 文件，列出每个project的克隆方式 (版本库地址、和工作区地址的对应关系、分支对应关系等)；
- repo sync：同步所有project到本地工作区；
- repo start：创建并切换到本地工作分支；
- Git相关命令：本地修改某些Project的代码，常规提交；
- repo upload：将代码修改发布到审核服务器；
- repo prune：功能开发完，合并后，安全移除过时主题分支；

## 相关链接

[Codenames, tags, and build numbers  |  Android Open Source Project](https://source.android.com/docs/setup/reference/build-numbers#build-targets)

[Build Android  |  Android Open Source Project](https://source.android.com/docs/setup/build/building)
