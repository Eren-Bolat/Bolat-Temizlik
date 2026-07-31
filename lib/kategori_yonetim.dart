import 'package:flutter/material.dart';
import 'data.dart';
import 'theme.dart';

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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            eskiKategori == null ? 'Yeni Kategori' : 'Kategoriyi Düzenle',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Kategori Adı',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.primaryDark, width: 2),
              ),
            ),
          ),
          actions: [
            TextButton(
              child: const Text('İptal'),
              onPressed: () => Navigator.pop(context),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Kaydet'),
              onPressed: () async {
                final yeniKategori = controller.text.trim();
                if (yeniKategori.isEmpty) return;

                if (kategoriler.any(
                    (k) => k.toLowerCase() == yeniKategori.toLowerCase())) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(this.context).showSnackBar(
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Kategoriyi Sil',
              style: TextStyle(fontWeight: FontWeight.w600)),
          content: Text(
              '"$kategori" kategorisini silmek istediğinizden emin misiniz?'),
          actions: [
            TextButton(
              child: const Text('İptal'),
              onPressed: () => Navigator.pop(context),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Sil'),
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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Kategorileri Yönet'),
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: kategoriler.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.category_outlined,
                      size: 56, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  Text('Henüz kategori yok.',
                      style:
                          TextStyle(color: Colors.grey.shade500, fontSize: 15)),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: kategoriler.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final kategori = kategoriler[index];
                // Count entries in this category
                final count = islemler
                    .where((i) => i.kategori == kategori)
                    .length;
                return Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    title: Text(kategori,
                        style: const TextStyle(
                            fontWeight: FontWeight.w500, fontSize: 15)),
                    subtitle: Text('$count kayıt',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          color: AppColors.primary,
                          onPressed: () =>
                              _kategoriDuzenle(eskiKategori: kategori),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, size: 20),
                          color: AppColors.error,
                          onPressed: () => _kategoriSil(kategori),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _kategoriDuzenle(),
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add_rounded),
      ),
    );
  }
}
