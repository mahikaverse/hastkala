import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/theme/app_colors.dart';

class WorkflowIncludedItem {
  final String id;
  String name;
  String label; // Price / Value e.g. ₹300
  int quantity;
  String notes;
  bool isFreeGift;
  String? localPath;
  String? remoteUrl;
  bool removeBg;
  bool isUploading;

  // Individual collage transform state
  double offsetX;
  double offsetY;
  double scale;
  double rotationDeg;

  WorkflowIncludedItem({
    required this.id,
    this.name = '',
    this.label = '',
    this.quantity = 1,
    this.notes = '',
    this.isFreeGift = true,
    this.localPath,
    this.remoteUrl,
    this.removeBg = true,
    this.isUploading = false,
    this.offsetX = 0.0,
    this.offsetY = 0.0,
    this.scale = 1.0,
    this.rotationDeg = 0.0,
  });

  factory WorkflowIncludedItem.fromJson(Map<String, dynamic> json) {
    return WorkflowIncludedItem(
      id: json['id']?.toString() ?? 'gift_${DateTime.now().microsecondsSinceEpoch}',
      name: json['name']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      notes: json['notes']?.toString() ?? '',
      isFreeGift: json['is_free_gift'] != false,
      remoteUrl: json['image_url']?.toString(),
      offsetX: (json['offset_x'] as num?)?.toDouble() ?? 0.0,
      offsetY: (json['offset_y'] as num?)?.toDouble() ?? 0.0,
      scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
      rotationDeg: (json['rotation_deg'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toBackendJson() => {
        'id': id,
        'name': name,
        'label': label,
        'quantity': quantity,
        'notes': notes,
        'is_free_gift': isFreeGift,
        if (remoteUrl != null) 'image_url': remoteUrl,
        'offset_x': offsetX,
        'offset_y': offsetY,
        'scale': scale,
        'rotation_deg': rotationDeg,
      };
}

class GiftDetailBlock {
  final String id;
  String heading;
  String body;

  GiftDetailBlock({
    required this.id,
    this.heading = '',
    this.body = '',
  });

  factory GiftDetailBlock.fromJson(Map<String, dynamic> json) {
    return GiftDetailBlock(
      id: json['id']?.toString() ?? 'blk_${DateTime.now().microsecondsSinceEpoch}',
      heading: json['heading']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'heading': heading,
        'body': body,
      };
}

class FreeGiftsEditorPanel extends StatelessWidget {
  final List<WorkflowIncludedItem> items;
  final List<GiftDetailBlock> detailBlocks;
  final String collageHeading;
  final double collageSpacing;
  final String layout;
  final int selectedIndex;
  final String bgHex;
  final bool isHi;
  final bool busy;
  final ValueChanged<int> onGiftCountChanged;
  final ValueChanged<String> onHeadingChanged;
  final ValueChanged<double> onSpacingChanged;
  final ValueChanged<String> onLayoutChanged;
  final ValueChanged<int> onSelectedIndexChanged;
  final ValueChanged<String> onBgHexChanged;
  final Future<void> Function(int index, ImageSource source) onPickImage;
  final ValueChanged<int> onRemoveItem;
  final VoidCallback onAddDetailBlock;
  final ValueChanged<int> onRemoveDetailBlock;
  final VoidCallback onChanged;
  final VoidCallback onGenerateInfographic;
  final String Function(String?) resolveUrl;

  const FreeGiftsEditorPanel({
    super.key,
    required this.items,
    required this.detailBlocks,
    required this.collageHeading,
    required this.collageSpacing,
    required this.layout,
    required this.selectedIndex,
    required this.bgHex,
    required this.isHi,
    required this.busy,
    required this.onGiftCountChanged,
    required this.onHeadingChanged,
    required this.onSpacingChanged,
    required this.onLayoutChanged,
    required this.onSelectedIndexChanged,
    required this.onBgHexChanged,
    required this.onPickImage,
    required this.onRemoveItem,
    required this.onAddDetailBlock,
    required this.onRemoveDetailBlock,
    required this.onChanged,
    required this.onGenerateInfographic,
    required this.resolveUrl,
  });

  static const _bgColors = [
    ('#FFFFFF', Color(0xFFFFFFFF)),
    ('#FAF7F2', Color(0xFFFAF7F2)),
    ('#F2F3F5', Color(0xFFF2F3F5)),
    ('#EDE5D8', Color(0xFFEDE5D8)),
  ];

  @override
  Widget build(BuildContext context) {
    final safeIdx = items.isEmpty ? -1 : selectedIndex.clamp(0, items.length - 1);
    final selectedItem = safeIdx >= 0 ? items[safeIdx] : null;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // 1. Free Gift Quantity Selection
        Text(
          isHi ? 'कितने फ्री गिफ्ट शामिल हैं?' : 'How many free gifts are included?',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.charcoal),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [1, 2, 3, 4, 5, 6].map((n) {
                    final sel = items.length == n;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text('$n', style: const TextStyle(fontWeight: FontWeight.w700)),
                        selected: sel,
                        selectedColor: AppColors.brown,
                        labelStyle: TextStyle(color: sel ? AppColors.cream : AppColors.charcoal),
                        onSelected: busy ? null : (_) => onGiftCountChanged(n),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Decrease',
              onPressed: busy || items.length <= 1 ? null : () => onGiftCountChanged(items.length - 1),
              icon: const Icon(Icons.remove_circle_outline, size: 20),
            ),
            Text('${items.length}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            IconButton(
              tooltip: 'Increase',
              onPressed: busy || items.length >= 12 ? null : () => onGiftCountChanged(items.length + 1),
              icon: const Icon(Icons.add_circle_outline, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 2. Collage Heading, Background & Spacing
        TextFormField(
          initialValue: collageHeading,
          onChanged: onHeadingChanged,
          decoration: InputDecoration(
            labelText: isHi ? 'कोलाज हेडिंग' : 'Collage Heading',
            hintText: "WHAT'S INCLUDED",
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              isHi ? 'बैकग्राउंड:' : 'Background:',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 8),
            ..._bgColors.map((b) {
              final sel = bgHex == b.$1;
              return GestureDetector(
                onTap: () => onBgHexChanged(b.$1),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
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
            const SizedBox(width: 8),
            Text(
              isHi ? 'दूरी:' : 'Spacing:',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            Expanded(
              child: Slider(
                value: collageSpacing.clamp(4.0, 28.0),
                min: 4.0,
                max: 28.0,
                activeColor: AppColors.brown,
                onChanged: onSpacingChanged,
              ),
            ),
          ],
        ),

        // Selected Gift Transform Controls (Size, Rotation, Reset)
        if (selectedItem != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF7F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${isHi ? 'चयनित गिफ्ट' : 'Selected'}: Gift ${safeIdx + 1}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.brown),
                    ),
                    const Spacer(),
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () {
                        selectedItem.offsetX = 0.0;
                        selectedItem.offsetY = 0.0;
                        selectedItem.scale = 1.0;
                        selectedItem.rotationDeg = 0.0;
                        onChanged();
                      },
                      child: Text(isHi ? 'रीसेट' : 'Reset', style: const TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
                Row(
                  children: [
                    SizedBox(width: 68, child: Text(isHi ? 'साइज़' : 'Size', style: const TextStyle(fontSize: 11.5))),
                    Expanded(
                      child: Slider(
                        value: selectedItem.scale.clamp(0.4, 2.0),
                        min: 0.4,
                        max: 2.0,
                        activeColor: AppColors.brown,
                        onChanged: (v) {
                          selectedItem.scale = v;
                          onChanged();
                        },
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text('${(selectedItem.scale * 100).round()}%', style: const TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
                Row(
                  children: [
                    SizedBox(width: 68, child: Text(isHi ? 'घुमाव' : 'Rotate', style: const TextStyle(fontSize: 11.5))),
                    Expanded(
                      child: Slider(
                        value: selectedItem.rotationDeg.clamp(-180.0, 180.0),
                        min: -180.0,
                        max: 180.0,
                        activeColor: AppColors.brown,
                        onChanged: (v) {
                          selectedItem.rotationDeg = v;
                          onChanged();
                        },
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text('${selectedItem.rotationDeg.round()}°', style: const TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        // 3. Individual Gift Upload Slots
        Text(
          isHi ? 'अलग-अलग गिफ्ट फोटो (बैकग्राउंड हटाकर)' : 'Individual Gift Photos (Auto Background Removed)',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.charcoal),
        ),
        const SizedBox(height: 8),
        ...List.generate(items.length, (i) {
          final item = items[i];
          final isSel = i == safeIdx;
          final resolved = resolveUrl(item.remoteUrl);
          return GestureDetector(
            onTap: () => onSelectedIndexChanged(i),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSel ? AppColors.brown : AppColors.borderLight,
                  width: isSel ? 2.0 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Cutout preview thumbnail
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6F6F6),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: item.isUploading
                            ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                            : resolved.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(resolved, fit: BoxFit.contain),
                                  )
                                : item.localPath != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.file(File(item.localPath!), fit: BoxFit.contain),
                                      )
                                    : const Icon(Icons.card_giftcard_rounded, color: AppColors.textSecondary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Gift ${i + 1}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  ),
                                  onPressed: busy ? null : () => onPickImage(i, ImageSource.camera),
                                  icon: const Icon(Icons.camera_alt_outlined, size: 15),
                                  label: Text(isHi ? 'कैमरा' : 'Camera', style: const TextStyle(fontSize: 11.5)),
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  ),
                                  onPressed: busy ? null : () => onPickImage(i, ImageSource.gallery),
                                  icon: const Icon(Icons.photo_library_outlined, size: 15),
                                  label: Text(
                                    resolved.isNotEmpty ? (isHi ? 'बदलें' : 'Replace') : (isHi ? 'गैलरी' : 'Gallery'),
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (items.length > 1)
                        IconButton(
                          tooltip: 'Remove Gift',
                          onPressed: busy ? null : () => onRemoveItem(i),
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          key: ValueKey('gift_name_${item.id}'),
                          initialValue: item.name,
                          onChanged: (v) {
                            item.name = v;
                            onChanged();
                          },
                          decoration: InputDecoration(
                            labelText: isHi ? 'गिफ्ट का नाम' : 'Gift Name',
                            hintText: 'e.g. Memory Card',
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          key: ValueKey('gift_price_${item.id}'),
                          initialValue: item.label,
                          onChanged: (v) {
                            item.label = v;
                            onChanged();
                          },
                          decoration: InputDecoration(
                            labelText: isHi ? 'कीमत / मूल्य' : 'Price / Value',
                            hintText: '₹300',
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 58,
                        child: TextFormField(
                          key: ValueKey('gift_qty_${item.id}'),
                          initialValue: '${item.quantity}',
                          keyboardType: TextInputType.number,
                          onChanged: (v) {
                            item.quantity = int.tryParse(v.trim()) ?? 1;
                            onChanged();
                          },
                          decoration: InputDecoration(
                            labelText: isHi ? 'मात्रा' : 'Qty',
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    key: ValueKey('gift_notes_${item.id}'),
                    initialValue: item.notes,
                    onChanged: (v) {
                      item.notes = v;
                      onChanged();
                    },
                    decoration: InputDecoration(
                      labelText: isHi ? 'वैकल्पिक नोट' : 'Optional Notes',
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),

        const Divider(height: 24),

        // 4. Custom Gift Details Text Blocks Section
        Row(
          children: [
            Expanded(
              child: Text(
                isHi ? 'गिफ्ट विवरण (Custom Gift Details)' : 'Gift Details',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.charcoal),
              ),
            ),
            TextButton.icon(
              onPressed: busy ? null : onAddDetailBlock,
              icon: const Icon(Icons.add_circle_outline, size: 18),
              label: Text(isHi ? 'ब्लॉक जोड़ें' : 'Add Block'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...List.generate(detailBlocks.length, (idx) {
          final blk = detailBlocks[idx];
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('blk_head_${blk.id}'),
                        initialValue: blk.heading,
                        onChanged: (v) {
                          blk.heading = v;
                          onChanged();
                        },
                        decoration: InputDecoration(
                          labelText: isHi ? 'हेडिंग' : 'Heading',
                          hintText: "WHAT'S INCLUDED",
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    if (detailBlocks.length > 1)
                      IconButton(
                        onPressed: () => onRemoveDetailBlock(idx),
                        icon: const Icon(Icons.delete_outline, size: 19, color: Colors.redAccent),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextFormField(
                  key: ValueKey('blk_body_${blk.id}'),
                  initialValue: blk.body,
                  maxLines: 3,
                  onChanged: (v) {
                    blk.body = v;
                    onChanged();
                  },
                  decoration: InputDecoration(
                    labelText: isHi ? 'विवरण / लिस्ट' : 'Description / Gift List',
                    hintText: '- Digital Camera – ₹1,200\n- Memory Card – ₹300',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
