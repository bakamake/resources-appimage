# Resources AppImage

从 [GNOME Resources](https://gitlab.gnome.org/GNOME/Incubator/resources) 上游源码构建，用 [Anylinux-AppImages](https://github.com/pkgforge-dev/Anylinux-AppImages) 的 quick-sharun 打包。

在已配置 `archbox` 的环境中执行：

```sh
./build-resources.sh
```

产物生成在本目录。AppImage 作为 GitHub Release 附件发布，不加入 Git 仓库。
