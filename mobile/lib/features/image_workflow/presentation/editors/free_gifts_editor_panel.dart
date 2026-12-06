import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/theme/app_colors.dart';

class WorkflowIncludedItem {
  final String id;
  String name;
  String label;
  bool isFreeGift;
  String? localPath;
  String? remoteUrl;
  bool removeBg;
  bool isUploading;

  WorkflowIncludedItem({
    required this.id,
    this.name = '',
    this.label = '',
    this.isFreeGift = false,
    this.localPath,
    this.remoteUrl,
    this.removeBg = true,
    this.isUploading = false,
  });

  Map<String, dynamic> toBackendJson() => {
        'id': id,
        'name': name,
        'label': label,
        'is_free_gift': isFreeGift,
        if (remoteUrl != null) 'image_url': remoteUrl,
      };
}

class FreeGiftsEditorPanel extends StatelessWidget {
  final List<WorkflowIncludedItem> items;
  final String layout;
  final int selectedIndex;
  final String bgHex;
  final bool isHi;
  final bool busy;
  final ValueChanged<String> onLayoutChanged;
  final ValueChanged<int> onSelectedIndexChanged;
  final ValueChanged<String> onBgHexChanged;
  final VoidCallback onAddItem;
  final Future<void> Function(int index, ImageSource source) onPickImage;
  final ValueChanged<int> onRemoveItem;
  final void Function(int oldIdx, int newIdx) onReorder;
  final VoidCallback onChanged;
  final VoidCallback onGenerateInfographic;
  final String Function(String?) resolveUrl;

  const FreeGiftsEditorPanel({
    super.key,
    required this.items,
    required this.layout,
    required this.selectedIndex,
    required this.bgHex,
    required this.isHi,
    required this.busy,
    required this.onLayoutChanged,
    required this.onSelectedIndexChanged,
    required this.onBgHexChanged,
    required this.onAddItem,
    required this.onPickImage,
    required this.onRemoveItem,
    required this.onReorder,
    required this.onChanged,
    required this.onGenerateInfographic,
    required this.resolveUrl,
  });

  static const _layouts = [
    ('main_with_accessories', 'Main + Included', 'मुख्य + उपहार'),
    ('individual_gift', 'Individual Gift', 'अकेला फ्री गिफ्ट'),
    ('all_arranged', 'All Arranged', 'सभी साथ में'),
    ('accessory_closeup', 'Accessory Close-up', 'एक्सेसरी क्लोज़-अप'),
  ];

  static const _bgColors = [
    ('#FFFFFF', Color(0xFFFFFFFF)),
    ('#FAF7F2', Color(0xFFFAF7F2)),
    ('#F2F3F5', Color(0xFFF2F3F5)),
    ('#EDE5D8', Color(0xFFEDE5D8)),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          isHi ? 'लेआउट चुनें (What\'s Included Layout)' : 'Infographic Layout',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.charcoal),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ..._layouts.map((l) {
                final sel = layout == l.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(isHi ? l.$3 : l.$2, style: const TextStyle(fontSize: 11.5)),
                    selected: sel,
                    selectedColor: AppColors.brown,
                    labelStyle: TextStyle(color: sel ? AppColors.cream : AppColors.charcoal),
                    onSelected: busy ? null : (_) => onLayoutChanged(l.$1),
                  ),
                );
              }),
              const SizedBox(width: 8),
              ..._bgColors.map((b) {
                final sel = bgHex == b.$1;
                return GestureDetector(
                  onTap: () => onBgHexChanged(b.$1),
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: b.$2,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: sel ? AppColors.brown : AppColors.border,
                        width: sel ? 2.5 : 1.0,
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ...List.generate(items.length, (i) {
          final item = items[i];
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            elevation: 0,
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: i == selectedIndex ? AppColors.brown : AppColors.borderLight,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => onSelectedIndexChanged(i),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: item.isUploading
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : (item.localPath != null
                                  ? Image.file(File(item.localPath!), fit: BoxFit.cover)
                                  : (item.remoteUrl != null
                                      ? Image.network(resolveUrl(item.remoteUrl), fit: BoxFit.contain)
                                      : const Icon(Icons.card_giftcard_rounded, size: 22))),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          children: [
                            TextFormField(
                              key: ValueKey('gift_name_${item.id}'),
                              initialValue: item.name,
                              decoration: InputDecoration(
                                hintText: isHi ? 'आइटम का नाम (जैसे Memory Card)' : 'Item name (e.g. Memory Card)',
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                border: const OutlineInputBorder(),
                              ),
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              onChanged: (v) {
                                item.name = v;
                                onChanged();
                              },
                            ),
                            const SizedBox(height: 4),
                            TextFormField(
                              key: ValueKey('gift_lbl_${item.id}'),
                              initialValue: item.label,
                              decoration: InputDecoration(
                                hintText: isHi ? 'छोटा लेबल (जैसे Free Charm / 32GB)' : 'Short label (e.g. Free Gift)',
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                border: const OutlineInputBorder(),
                              ),
                              style: const TextStyle(fontSize: 11.5),
                              onChanged: (v) {
                                item.label = v;
                                onChanged();
                              },
                            ),
                          ],
                        ),
                      ),
                      Column(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                            onPressed: () => onRemoveItem(i),
                            visualDensity: VisualDensity.compact,
                          ),
                          if (i > 0)
                            IconButton(
                              icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                              onPressed: () => onReorder(i, i - 1),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      InkWell(
                        onTap: () {
                          item.isFreeGift = !item.isFreeGift;
                          onChanged();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: item.isFreeGift ? const Color(0xFFFFE4E6) : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: item.isFreeGift ? const Color(0xFFE11D48) : AppColors.border,
                            ),
                          ),
                          child: Text(
                            item.isFreeGift
                                ? (isHi ? '★ फ्री गिफ्ट' : '★ Free Gift')
                                : (isHi ? 'साथ में शामिल' : 'Included Accessory'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: item.isFreeGift ? const Color(0xFFE11D48) : AppColors.charcoal,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: busy ? null : () => onPickImage(i, ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined, size: 15),
                        label: Text(isHi ? 'कैमरा' : 'Camera', style: const TextStyle(fontSize: 11)),
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      ),
                      TextButton.icon(
                        onPressed: busy ? null : () => onPickImage(i, ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 15),
                        label: Text(isHi ? 'गैलरी' : 'Gallery', style: const TextStyle(fontSize: 11)),
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onAddItem,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: Text(isHi ? 'आइटम / फ्री गिफ्ट जोड़ें' : 'Add Item / Free Gift'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.brown,
                  side: const BorderSide(color: AppColors.brown),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: busy || items.isEmpty ? null : onGenerateInfographic,
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(isHi ? 'ग्राफ़िक बनाएं' : 'Generate Preview'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.terracotta,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
