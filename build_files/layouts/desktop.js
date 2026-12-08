// 바탕화면은 그림 배경화면을 쓰고, 그림은 전역 테마가 지정합니다. (전역 테마의 배치에만 붙임)
var ds = desktops()
for (var i = 0; i < ds.length; i++) {
    ds[i].wallpaperPlugin = "org.kde.image"
}
