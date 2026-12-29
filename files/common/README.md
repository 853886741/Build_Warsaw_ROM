# files/common 覆盖目录

这个目录下放的文件/目录会在解包后、重打包前按**相对 `images/` 的路径**覆盖进分区树。

例如：
```
files/common/
└── mi_ext/
    └── etc/
        └── some.conf      →  覆盖 images/mi_ext/etc/some.conf
└── system_ext/
    └── etc/
        └── permission/xxx.xml
```

目前为空（预留占位）。把你的 overlay 文件放进来即可。
