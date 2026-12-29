# files/twrp

可选：把适用于 warsaw（K90 Ultra / K100）的 TWRP recovery.img 放这里，
命名为 `recovery.img`。构建时会自动拷到刷机包的 `images/recovery.img`，
`flash_all.sh/.bat` 也会一并刷入 recovery。

注意：TWRP 镜像必须与当前系统版本/安全补丁匹配，刷错可能导致 recovery 进不去。
