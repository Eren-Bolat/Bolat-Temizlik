import 'package:flutter/material.dart';
import 'data.dart';

class KategoriYonetimSayfasi extends StatefulWidget {
  const KategoriYonetimSayfasi({super.key});

  @override
  State<KategoriYonetimSayfasi> createState() => _KategoriYonetimSayfasiState();
}

class _KategoriYonetimSayfasiState extends State<KategoriYonetimSayfasi> {
  void _kategoriDuzenle({String? eskiKategori}) {
    final controller = TextEditingController(text: eskiKategori ?? '');
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(eskiKategori == null ? 'Yeni Kategori' : 'Kategoriyi Düzenle'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Kategori Adı'),
          ),
          actions: [
            TextButton(
              child: const Text('İptal'),
              onPressed: () => Navigator.pop(context),
            ),
            ElevatedButton(
              child: const Text('Kaydet'),
              onPressed: () async {
                final yeniKategori = controller.text.trim();
                if (yeniKategori.isEmpty) return;

                if (kategoriler.any((k) => k.toLowerCase() == yeniKategori.toLowerCase())) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Bu kategori zaten mevcut.')),
                  );
                  return;
                }

                setState(() {
                  if (eskiKategori == null) {
                    kategoriler.add(yeniKategori);
                  } else {
                    for (var islem in islemler) {
                      if (islem.kategori == eskiKategori) {
                        islem.kategori = yeniKategori;
                      }
                    }
                    final index = kategoriler.indexOf(eskiKategori);
                    if (index != -1) {
                      kategoriler[index] = yeniKategori;
                    }
                  }
                });
                await saveData();
                if (mounted) Navigator.pop(context);
              },
            ),
          ],
        );
      },
    );
  }

  void _kategoriSil(String kategori) {
    if (islemler.any((islem) => islem.kategori == kategori)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bu kategori kullanıldığı için silinemez.')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Kategoriyi Sil'),
          content: Text('"$kategori" kategorisini silmek istediğinizden emin misiniz?'),
          actions: [
            TextButton(
              child: const Text('İptal'),
              onPressed: () => Navigator.pop(context),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Sil', style: TextStyle(color: Colors.white)),
              onPressed: () async {
                setState(() {
                  kategoriler.remove(kategori);
                });
                await saveData();
                if (mounted) Navigator.pop(context);
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kategorileri Yönet'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
      ),
      body: ListView.builder(
        itemCount: kategoriler.length,
        itemBuilder: (context, index) {
          final kategori = kategoriler[index];
          return ListTile(
            title: Text(kategori),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.blue),
                  onPressed: () => _kategoriDuzenle(eskiKategori: kategori),
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _kategoriSil(kategori),
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _kategoriDuzenle(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
