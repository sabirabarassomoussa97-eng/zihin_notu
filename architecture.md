# Zihin Notu - Sesli Not Alma Uygulaması
## Mimari Dokümantasyon

### Proje Özeti
Sesli komutlarla çalışan akıllı not alma uygulaması. Kullanıcı konuşarak not alabilir, notlar metne dönüştürülür, kategorilere ayrılır ve hatırlatıcılar eklenebilir.

### Teknoloji Stack
- **Flutter**: Cross-platform mobil uygulama
- **speech_to_text**: Sesli konuşmayı metne dönüştürme
- **flutter_local_notifications**: Hatırlatıcı bildirimleri
- **shared_preferences**: Yerel veri saklama
- **intl**: Tarih/saat formatlama

### Veri Modelleri (lib/models/)

#### 1. User Model
```dart
- id: String
- name: String
- email: String
- createdAt: DateTime
- updatedAt: DateTime
```

#### 2. Note Model
```dart
- id: String
- userId: String
- title: String
- content: String
- category: String (ders, alışveriş, toplantı, kişisel, diğer)
- hasReminder: bool
- reminderDateTime: DateTime?
- isCompleted: bool
- createdAt: DateTime
- updatedAt: DateTime
```

#### 3. Category Model
```dart
- id: String
- name: String
- icon: IconData
- color: Color
```

### Servis Katmanı (lib/services/)

#### 1. NoteService
- Notları yerel storage'da CRUD işlemleri
- Kategoriye göre filtreleme
- Arama fonksiyonları
- Sample data oluşturma

#### 2. ReminderService
- Hatırlatıcı oluşturma/silme
- Bildirim zamanlama
- Flutter local notifications entegrasyonu

#### 3. SpeechService
- Speech-to-text entegrasyonu
- Mikrofon izinleri kontrolü
- Dinleme durumu yönetimi

#### 4. StorageService
- Shared preferences wrapper
- JSON serialize/deserialize işlemleri

### UI Katmanı (lib/screens/)

#### 1. HomePage
- Notların liste görünümü
- Kategori filtreleme tabs
- FAB ile yeni not ekleme
- Arama çubuğu
- Not kartları (tıklanabilir)

#### 2. AddNotePage
- Büyük mikrofon butonu (merkezi)
- Canlı transkript görünümü
- Manuel metin düzenleme
- Kategori seçimi
- Hatırlatıcı ekleme seçeneği
- Kaydet butonu

#### 3. NoteDetailPage
- Not içeriği görüntüleme
- Düzenleme modu
- Hatırlatıcı bilgisi
- Silme/Paylaşma seçenekleri

### Widget Bileşenleri (lib/widgets/)

#### 1. NoteCard
- Not başlığı, önizleme
- Kategori göstergesi (renk ve icon)
- Hatırlatıcı ikonu (varsa)
- Tarih bilgisi

#### 2. CategoryChip
- Kategori seçimi için chip
- Seçili/seçili değil durumları

#### 3. MicrophoneButton
- Animasyonlu mikrofon butonu
- Dinleme durumu göstergesi
- Pulse animasyonu

#### 4. EmptyStateWidget
- Liste boşken gösterilecek widget

### İş Mantığı Akışı

1. **Sesli Not Alma**:
   - Kullanıcı mikrofon butonuna basar
   - Mikrofon izni kontrolü
   - Speech-to-text başlar
   - Transkript canlı güncellenir
   - Kullanıcı durdurur veya otomatik durur
   - Not kaydedilir

2. **Hatırlatıcı**:
   - Kullanıcı not oluştururken hatırlatıcı ekler
   - Tarih/saat seçimi
   - Bildirim zamanlanır
   - Zamanı gelince bildirim gönderilir

3. **Filtreleme ve Arama**:
   - Kategori tabları ile filtreleme
   - Arama çubuğu ile metin arama
   - Sonuçlar anlık güncellenir

### Implementasyon Adımları

1. **Veri Katmanı**:
   - User, Note, Category modellerini oluştur
   - toJson, fromJson, copyWith metodlarını ekle

2. **Servis Katmanı**:
   - StorageService ile shared_preferences wrapper
   - NoteService ile CRUD ve sample data
   - SpeechService ile speech-to-text entegrasyonu
   - ReminderService ile bildirim sistemi

3. **UI - HomePage**:
   - Not listesi görünümü
   - Kategori tabs
   - Arama fonksiyonu
   - NoteCard widget

4. **UI - AddNotePage**:
   - Mikrofon butonu ve animasyonlar
   - Canlı transkript
   - Kategori ve hatırlatıcı seçimi
   - Kaydetme işlevi

5. **UI - NoteDetailPage**:
   - Not detayları
   - Düzenleme ve silme

6. **Tema Güncellemeleri**:
   - Modern, şık renk paleti
   - Bol boşluk, yumuşak köşeler
   - Elegant fontlar (Poppins/SF Pro tarzı)

7. **İzinler ve Konfigürasyon**:
   - Android: Mikrofon, bildirim izinleri
   - iOS: Mikrofon, bildirim izinleri

8. **Test ve Debug**:
   - Dart analyze ile hata kontrolü
   - Fonksiyonel test

### Dosya Yapısı
```
lib/
├── main.dart
├── theme.dart
├── models/
│   ├── user.dart
│   ├── note.dart
│   └── category.dart
├── services/
│   ├── storage_service.dart
│   ├── note_service.dart
│   ├── speech_service.dart
│   └── reminder_service.dart
├── screens/
│   ├── home_page.dart
│   ├── add_note_page.dart
│   └── note_detail_page.dart
└── widgets/
    ├── note_card.dart
    ├── category_chip.dart
    ├── microphone_button.dart
    └── empty_state_widget.dart
```

### Önemli Notlar
- Yerel storage kullanılacak (Firebase kullanılmayacak)
- Sample data ile başlayacak
- Modern, minimal tasarım
- Türkçe dil desteği
- Erişilebilirlik öncelikli
