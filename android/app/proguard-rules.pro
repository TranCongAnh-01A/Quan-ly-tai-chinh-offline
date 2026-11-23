# google_mlkit_text_recognition chỉ đóng gói model chữ Latin (đủ cho tiếng
# Việt). Code plugin vẫn tham chiếu các bộ chữ Trung/Devanagari/Nhật/Hàn
# (compileOnly) nên R8 báo thiếu class — app không bao giờ gọi tới chúng.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
