import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'farm_job_chat.dart';
import 'farm_jobs_models.dart';
import 'farm_jobs_tab.dart';
import 'listing_photo_description.dart';
import 'listing_photos.dart';
import 'nearby_equipment_map.dart';
import 'pickup_map.dart';
import 'resident_app_bar.dart';
import 'padaro_floating_nav_bar.dart';
import 'resident_theme.dart';
import 'resident_ui.dart';
import 'padaro_skeleton.dart';

Future<PostgrestList> loadActiveEquipmentCategories(
  SupabaseClient client,
) async {
  try {
    return await client
        .from('equipment_categories')
        .select('category_id, category_name, description')
        .order('category_name');
  } catch (_) {
    // Graceful fallback when an environment or test mock omits categories.
    return const [];
  }
}

Widget equipmentCategoryDropdownField({
  Key? key,
  required PostgrestList categories,
  required int? categoryId,
  required bool enabled,
  required ValueChanged<int?> onChanged,
}) {
  final validCategoryId =
      categories.any((category) => category['category_id'] == categoryId)
      ? categoryId
      : null;
  return DropdownButtonFormField<int?>(
    key: key,
    initialValue: validCategoryId,
    isExpanded: true,
    decoration: const InputDecoration(
      labelText: 'Category',
      hintText: 'Optional',
    ),
    items: [
      const DropdownMenuItem<int?>(value: null, child: Text('No category')),
      for (final category in categories)
        if (category['category_id'] case final int id)
          DropdownMenuItem<int?>(
            value: id,
            child: Text(
              category['category_name'] as String? ?? 'Other',
              overflow: TextOverflow.ellipsis,
            ),
          ),
    ],
    onChanged: enabled ? onChanged : null,
  );
}

class CreateBorrowListing extends StatefulWidget {
  const CreateBorrowListing({
    super.key,
    required this.client,
    this.requirePhoto = true,
  });

  final SupabaseClient client;
  final bool requirePhoto;

  @override
  State<CreateBorrowListing> createState() => _CreateBorrowListingState();
}

class _CreateBorrowListingState extends State<CreateBorrowListing> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _pickupLocation = TextEditingController();
  final _itemValue = TextEditingController();
  final _deposit = TextEditingController(text: '100');
  final _rate = TextEditingController();
  bool _depositManuallyEdited = false;
  PostgrestList _categories = const [];
  int? _categoryId;
  PickupCoordinates? _pickupCoordinates;
  final List<CompressedListingPhoto> _selectedPhotos = [];
  int? _pendingUploadListingId;
  bool _pickingPhoto = false;
  bool _describingPhoto = false;
  String? _describeError;
  bool _saving = false;
  String? _photoError;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final categories = await loadActiveEquipmentCategories(widget.client);
    if (!mounted || categories.isEmpty) return;
    setState(() {
      _categories = categories;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _pickupLocation.dispose();
    _itemValue.dispose();
    _deposit.dispose();
    _rate.dispose();
    super.dispose();
  }

  void _syncDepositFromItemValue(String raw) {
    final parsed = num.tryParse(raw.trim());
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      if (!_depositManuallyEdited) {
        _deposit.text = '100';
      }
      setState(() {});
      return;
    }
    if (!_depositManuallyEdited) {
      final rawDeposit = parsed * 0.20;
      final suggested = rawDeposit < 100 ? 100 : rawDeposit;
      _deposit.text = suggested % 1 == 0
          ? suggested.toInt().toString()
          : suggested.toStringAsFixed(2);
    }
    setState(() {});
  }

  void _resetDepositToTwentyPercent() {
    setState(() {
      _depositManuallyEdited = false;
      _syncDepositFromItemValue(_itemValue.text);
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_pickingPhoto || _saving) return;
    if (_selectedPhotos.length >= kMaxCreateListingPhotos) {
      setState(
        () => _photoError =
            'You can attach up to $kMaxCreateListingPhotos photos here.',
      );
      return;
    }
    setState(() {
      _pickingPhoto = true;
      _photoError = null;
    });
    try {
      final compressed = await pickAndCompressListingPhoto(source);
      if (!mounted || compressed == null) return;
      setState(() {
        _selectedPhotos.add(compressed);
        _photoError = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _photoError = 'Could not process that photo. Try another JPG, PNG, or WebP image.',
        );
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<void> _describeFromPhoto() async {
    if (_describingPhoto || _saving || _selectedPhotos.isEmpty) return;
    if (_description.text.trim().isNotEmpty) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Replace your description?'),
          content: const Text(
            'The description you typed will be replaced with one written from your first photo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep mine'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    setState(() {
      _describingPhoto = true;
      _describeError = null;
    });
    try {
      final description = await describeListingPhoto(
        widget.client,
        _selectedPhotos.first,
      );
      if (!mounted) return;
      _description.text = description;
    } on ListingPhotoDescriptionException catch (error) {
      if (mounted) setState(() => _describeError = error.message);
    } finally {
      if (mounted) setState(() => _describingPhoto = false);
    }
  }

  Future<bool> _uploadSelectedPhotos(int listingId) async {
    while (_selectedPhotos.isNotEmpty) {
      final next = _selectedPhotos.first;
      await uploadListingPhoto(widget.client, listingId, next);
      _selectedPhotos.removeAt(0);
    }
    return true;
  }

  Future<void> _save() async {
    if (_saving || _pickingPhoto) return;
    if (_pendingUploadListingId case final existingId?) {
      setState(() {
        _saving = true;
        _photoError = null;
        _error = null;
      });
      try {
        await _uploadSelectedPhotos(existingId);
        if (mounted) Navigator.pop(context, true);
      } catch (_) {
        if (mounted) {
          setState(() {
            _saving = false;
            _photoError = 'Photo upload still failed. Check your connection and tap Retry photo upload.';
          });
        }
      }
      return;
    }

    final formValid = _form.currentState!.validate();
    if (widget.requirePhoto && _selectedPhotos.isEmpty) {
      setState(() {
        _photoError =
            'Add at least one photo of your equipment before listing.';
      });
      return;
    }
    if (!formValid) return;
    setState(() {
      _saving = true;
      _error = null;
      _photoError = null;
    });
    try {
      final created = await widget.client.rpc(
        'create_equipment_listing',
        params: {
          'equipment_name': _name.text.trim(),
          'equipment_description': _description.text.trim(),
          'offer': 'rent',
          'daily_rate': num.parse(_rate.text.trim()),
          if (_categoryId != null) 'target_category_id': _categoryId,
          if (_pickupLocation.text.trim().isNotEmpty)
            'target_pickup_location': _pickupLocation.text.trim(),
          'target_deposit_amount': num.parse(_deposit.text.trim()),
          if (_pickupCoordinates case final coords?) ...{
            'target_pickup_lat': coords.lat,
            'target_pickup_lng': coords.lng,
          },
        },
      );
      final listingId = created is num ? created.toInt() : null;
      if (_selectedPhotos.isNotEmpty && listingId != null) {
        try {
          await _uploadSelectedPhotos(listingId);
        } catch (_) {
          if (mounted) {
            setState(() {
              _saving = false;
              _pendingUploadListingId = listingId;
              _photoError = 'Listing created, but photo upload failed. Tap Retry photo upload below.';
            });
          }
          return;
        }
      }
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.code == '42501'
              ? 'Verify your ID before creating a listing.'
              : error.code == '22023' && error.message.isNotEmpty
              ? error.message
              : 'Could not create the listing. Try again.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not create the listing. Try again.';
        });
      }
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);
    final detailsEnabled = !_saving && _pendingUploadListingId == null;
    return PopScope(
      canPop: !_saving && _pendingUploadListingId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving && _pendingUploadListingId != null) {
          Navigator.pop(context, true);
        }
      },
      child: Scaffold(
        appBar: const ResidentAppBar(title: 'Add listing'),
        body: SafeArea(
          child: Form(
            key: _form,
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(PadaroSpace.lg),
              children: [
                Container(
                  padding: const EdgeInsets.all(PadaroSpace.md),
                  decoration: BoxDecoration(
                    color: status.background[PadaroTone.info],
                    borderRadius: BorderRadius.circular(PadaroRadius.md),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.verified_user_outlined,
                          size: 18,
                          color: status.foreground[PadaroTone.info],
                        ),
                      ),
                      const SizedBox(width: PadaroSpace.sm),
                      Expanded(
                        child: Text(
                          'Your item will appear in Explore after admin review.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: status.foreground[PadaroTone.info],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: PadaroSpace.md),
                Container(
                  padding: const EdgeInsets.all(PadaroSpace.lg),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(PadaroRadius.lg),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Equipment details',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: PadaroSpace.xs),
                      Text(
                        'Share the condition, size, and included parts so renters know what to expect.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: PadaroSpace.lg),
                      // Compressed item photo picker
                      Container(
                        padding: const EdgeInsets.all(PadaroSpace.md),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(PadaroRadius.md),
                          border: Border.all(
                            color: _photoError != null
                                ? colors.error
                                : colors.outlineVariant,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              widget.requirePhoto
                                  ? 'Item photos * (${_selectedPhotos.length}/$kMaxCreateListingPhotos)'
                                  : 'Item photos (${_selectedPhotos.length}/$kMaxCreateListingPhotos)',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: PadaroSpace.xs),
                            Text(
                              'Photos are automatically optimized for fast upload.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: PadaroSpace.sm),
                            if (_selectedPhotos.isNotEmpty) ...[
                              SizedBox(
                                height: 148,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _selectedPhotos.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: PadaroSpace.sm),
                                  itemBuilder: (context, index) {
                                    final photo = _selectedPhotos[index];
                                    return SizedBox(
                                      width: 148,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Expanded(
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        PadaroRadius.md,
                                                      ),
                                                  child: Image.memory(
                                                    photo.bytes,
                                                    fit: BoxFit.cover,
                                                    semanticLabel:
                                                        'Selected equipment photo ${index + 1}',
                                                  ),
                                                ),
                                                if (index == 0)
                                                  Positioned(
                                                    left: 6,
                                                    top: 6,
                                                    child: Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal:
                                                                PadaroSpace.sm,
                                                            vertical:
                                                                PadaroSpace.xs,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: 0.65,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              PadaroRadius.pill,
                                                            ),
                                                      ),
                                                      child: const Text(
                                                        'Cover',
                                                        style: TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                Positioned(
                                                  right: 0,
                                                  top: 0,
                                                  child: IconButton(
                                                    tooltip:
                                                        'Remove photo ${index + 1}',
                                                    onPressed: _saving
                                                        ? null
                                                        : () => setState(
                                                            () =>
                                                                _selectedPhotos
                                                                    .removeAt(
                                                                      index,
                                                                    ),
                                                          ),
                                                    style: IconButton.styleFrom(
                                                      backgroundColor: Colors
                                                          .black
                                                          .withValues(
                                                            alpha: 0.65,
                                                          ),
                                                      foregroundColor:
                                                          Colors.white,
                                                      minimumSize: const Size(
                                                        48,
                                                        48,
                                                      ),
                                                      tapTargetSize:
                                                          MaterialTapTargetSize
                                                              .padded,
                                                    ),
                                                    icon: const Icon(
                                                      Icons.close_rounded,
                                                      size: 20,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(
                                            height: PadaroSpace.xs,
                                          ),
                                          Text(
                                            'Compressed to ${photo.formattedSize} · ready to upload',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color:
                                                      status
                                                          .foreground[PadaroTone
                                                          .success],
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: PadaroSpace.sm),
                            ],
                            if (_selectedPhotos.length <
                                kMaxCreateListingPhotos)
                              Wrap(
                                spacing: PadaroSpace.sm,
                                runSpacing: PadaroSpace.xs,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _saving || _pickingPhoto
                                        ? null
                                        : () => _pickPhoto(ImageSource.camera),
                                    icon: const Icon(
                                      Icons.photo_camera_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      _pickingPhoto
                                          ? 'Compressing…'
                                          : 'Take photo',
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _saving || _pickingPhoto
                                        ? null
                                        : () => _pickPhoto(ImageSource.gallery),
                                    icon: const Icon(
                                      Icons.photo_library_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Gallery'),
                                  ),
                                ],
                              ),
                            if (_photoError case final err?) ...[
                              const SizedBox(height: PadaroSpace.sm),
                              PadaroErrorBanner(message: err),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: PadaroSpace.md),
                      TextFormField(
                        controller: _name,
                        enabled: detailsEnabled,
                        decoration: const InputDecoration(
                          labelText: 'Equipment name',
                          hintText:
                              'e.g. Kubota Hand Tractor or 5kVA Generator',
                        ),
                        textInputAction: TextInputAction.next,
                        validator: _required,
                      ),
                      const SizedBox(height: PadaroSpace.md),
                      if (_categories.isNotEmpty) ...[
                        equipmentCategoryDropdownField(
                          categories: _categories,
                          categoryId: _categoryId,
                          enabled: detailsEnabled,
                          onChanged: (value) =>
                              setState(() => _categoryId = value),
                        ),
                        const SizedBox(height: PadaroSpace.md),
                      ],
                      TextFormField(
                        controller: _description,
                        enabled: detailsEnabled,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          hintText: 'Condition, included accessories, and pickup notes',
                          alignLabelWithHint: true,
                        ),
                        minLines: 3,
                        maxLines: 6,
                        validator: _required,
                      ),
                      if (_selectedPhotos.isNotEmpty) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const ValueKey('describe-from-photo'),
                            onPressed: detailsEnabled && !_describingPhoto
                                ? _describeFromPhoto
                                : null,
                            icon: _describingPhoto
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.auto_awesome_outlined,
                                    size: 18,
                                  ),
                            label: Text(
                              _describingPhoto
                                  ? 'Describing your photo…'
                                  : 'Write description from photo',
                            ),
                          ),
                        ),
                        if (_describeError case final err?)
                          PadaroErrorBanner(message: err),
                      ],
                      const SizedBox(height: PadaroSpace.md),
                      TextFormField(
                        controller: _pickupLocation,
                        enabled: detailsEnabled,
                        decoration: const InputDecoration(
                          labelText: 'Pickup location (optional)',
                          hintText:
                              'e.g. Purok 3, Brgy. Casisang, Malaybalay City',
                          prefixIcon: Icon(Icons.location_on_outlined),
                        ),
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          if ((value?.trim().length ?? 0) > 200) {
                            return 'Keep pickup location under 200 characters.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: PadaroSpace.md),
                      PickupPinField(
                        coordinates: _pickupCoordinates,
                        enabled: detailsEnabled,
                        onChanged: (coords) =>
                            setState(() => _pickupCoordinates = coords),
                        onSuggestedLandmark: (label) {
                          if (_pickupLocation.text.trim().isEmpty) {
                            _pickupLocation.text = label;
                          }
                        },
                      ),
                      const SizedBox(height: PadaroSpace.md),
                      TextFormField(
                        controller: _rate,
                        decoration: const InputDecoration(
                          labelText: 'Daily rental rate (₱)',
                          prefixText: '₱ ',
                          suffixText: '/ day',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        enabled: detailsEnabled,
                        validator: (value) {
                          final rate = num.tryParse((value ?? '').trim());
                          return rate == null ||
                                  !rate.isFinite ||
                                  rate <= 0 ||
                                  rate > 9999999999.99
                              ? 'Enter a positive daily rate.'
                              : null;
                        },
                      ),
                      const SizedBox(height: PadaroSpace.md),
                      TextFormField(
                        controller: _itemValue,
                        decoration: const InputDecoration(
                          labelText: 'Item actual price (optional)',
                          prefixText: '₱ ',
                          helperText:
                              'Auto-fills 20% deposit below (min ₱100).',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        enabled: detailsEnabled,
                        onChanged: _syncDepositFromItemValue,
                      ),
                      const SizedBox(height: PadaroSpace.md),
                      TextFormField(
                        controller: _deposit,
                        decoration: InputDecoration(
                          labelText: 'Refundable deposit (₱)',
                          prefixText: '₱ ',
                          helperText: 'Suggested 20% deposit (editable). A cancellation fee may apply if cancelled midway.',
                          helperMaxLines: 2,
                          suffixIcon:
                              _depositManuallyEdited &&
                                  (num.tryParse(_itemValue.text.trim()) ?? 0) >
                                      0
                              ? TextButton(
                                  onPressed: detailsEnabled
                                      ? _resetDepositToTwentyPercent
                                      : null,
                                  child: const Text('Use 20%'),
                                )
                              : null,
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        enabled: detailsEnabled,
                        onChanged: (_) {
                          if (!_depositManuallyEdited) {
                            setState(() => _depositManuallyEdited = true);
                          }
                        },
                        validator: (value) {
                          final deposit = num.tryParse((value ?? '').trim());
                          return deposit == null ||
                                  !deposit.isFinite ||
                                  deposit < 100 ||
                                  deposit > 9999999999.99
                              ? 'Enter a deposit of at least ₱100.'
                              : null;
                        },
                      ),
                      if (_error case final error?) ...[
                        const SizedBox(height: PadaroSpace.md),
                        PadaroErrorBanner(message: error),
                      ],
                      const SizedBox(height: PadaroSpace.lg),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: PadaroControlHeight.standard,
                        ),
                        child: FilledButton(
                          onPressed: _saving ? null : _save,
                          child: Text(
                            _saving
                                ? 'Saving…'
                                : _pendingUploadListingId != null
                                ? 'Retry photo upload'
                                : 'Create listing',
                          ),
                        ),
                      ),
                      const SizedBox(height: PadaroSpace.sm),
                      Text(
                        'You can add more photos and block unavailable dates after creating.',
                        textAlign: TextAlign.start,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BrowseBorrowListings extends StatefulWidget {
  const BrowseBorrowListings({
    super.key,
    required this.client,
    this.onRequestSent,
    this.appBarActions,
    this.showBrandHeader = false,
    this.isVerified = true,
    this.hasIdDocument = true,
    this.onVerifyId,
    this.greetingName,
    this.roleMode = PadaroRoleMode.borrowing,
    this.onRoleModeChanged,
    this.lendingBadgeCount = 0,
    this.activeRequestsCount = 0,
    this.onOpenRequests,
    this.onOpenJobs,
    this.onJobApplied,
    this.scrollController,
    this.onShowGuide,
    this.searchBarKey,
    this.filterBarKey,
    this.roleModeSwitchKey,
  });

  final SupabaseClient client;

  /// When set, Explore is embedded as a home tab: after a request is sent this
  /// is called instead of closing the screen.
  final VoidCallback? onRequestSent;
  final List<Widget>? appBarActions;
  final bool showBrandHeader;
  final bool isVerified;
  final bool hasIdDocument;
  final VoidCallback? onVerifyId;
  final String? greetingName;
  final PadaroRoleMode roleMode;
  final ValueChanged<PadaroRoleMode>? onRoleModeChanged;
  final int lendingBadgeCount;
  final int activeRequestsCount;
  final VoidCallback? onOpenRequests;
  final VoidCallback? onOpenJobs;
  final VoidCallback? onJobApplied;
  final ScrollController? scrollController;
  final VoidCallback? onShowGuide;
  final Key? searchBarKey;
  final Key? filterBarKey;
  final Key? roleModeSwitchKey;

  @override
  State<BrowseBorrowListings> createState() => _BrowseBorrowListingsState();
}

class _BrowseBorrowListingsState extends State<BrowseBorrowListings> {
  final _query = TextEditingController();
  final Map<int, Future<String?>> _coverPhotoFutures = {};
  Timer? _searchDebounce;
  late DateTimeRange _dates;
  late Future<PostgrestList> _results;
  PostgrestList _categories = const [];
  int? _categoryId;
  final String _mode = 'rent';
  List<FarmJob> _farmJobs = const [];
  bool _applyingJob = false;
  NearbyLocationSelection? _nearbyLocation;
  PostgrestList _latestItems = const [];

  @override
  void initState() {
    super.initState();
    final today = DateUtils.dateOnly(DateTime.now());
    _dates = DateTimeRange(start: today, end: today);
    _nearbyLocation = padaroNearbyLocation.value;
    padaroNearbyLocation.addListener(_onSharedNearbyLocationChanged);
    _results = _search();
    _loadCategories();
    _loadFarmJobs();
    _loadSavedNearbyLocation();
  }

  void _onSharedNearbyLocationChanged() {
    if (!mounted) return;
    final next = padaroNearbyLocation.value;
    if (_nearbyLocation == next) return;
    setState(() => _nearbyLocation = next);
  }

  Future<void> _loadSavedNearbyLocation() async {
    final saved = await loadNearbyLocation();
    if (!mounted || saved == null) return;
    setState(() => _nearbyLocation = saved);
  }

  Future<void> _pickNearbyLocation() async {
    final result = await Navigator.of(context).push<PickupPinSelection>(
      MaterialPageRoute(
        builder: (_) => PickupPinPickerScreen(
          initial: _nearbyLocation?.coordinates,
          title: 'Choose your area',
          instructionText:
              'Drag the map to choose where to search nearby equipment.',
          confirmLabel: 'Show equipment near here',
          saveAsUsualPickup: false,
        ),
      ),
    );
    if (!mounted || result == null) return;
    final label = (result.city?.trim().isNotEmpty ?? false)
        ? result.city!.trim()
        : extractCityLabel(result.suggestedAddress) ??
              result.coordinates.formatted;
    final selection = NearbyLocationSelection(
      coordinates: result.coordinates,
      label: label,
      radiusKm: _nearbyLocation?.radiusKm,
    );
    await saveNearbyLocation(selection);
    if (!mounted) return;
    setState(() => _nearbyLocation = selection);
  }

  List<NearbyEquipmentItem> _toNearbyItems(PostgrestList items) {
    final nearbyItems = <NearbyEquipmentItem>[];
    for (final item in items) {
      final coords = PickupCoordinates.fromRow(item);
      if (coords == null) continue;
      final id = item['listing_id'] as int;
      nearbyItems.add(
        NearbyEquipmentItem(
          id: id,
          title: item['item_name'] as String? ?? 'Equipment',
          priceLabel: _price(item),
          category: item['category_name'] as String?,
          pickupLocation: item['pickup_location'] as String?,
          coordinates: coords,
          photoUrlFuture: _coverPhotoFor(id),
        ),
      );
    }
    return nearbyItems;
  }

  List<NearbyEquipmentItem> _toNearbyJobItems(List<FarmJob> jobs) {
    final nearbyJobs = <NearbyEquipmentItem>[];
    for (final job in jobs) {
      final coords = job.coordinates;
      if (coords == null) continue;
      final badge = job.cropType != null
          ? '${job.taskType.label} · ${job.cropType}'
          : job.taskType.label;
      nearbyJobs.add(
        NearbyEquipmentItem(
          id: job.jobId,
          kind: NearbyMapPinKind.job,
          title: job.title,
          priceLabel: job.paySummary,
          priceUnitSuffix: '',
          category: job.taskType.label,
          badgeLabel: badge,
          pickupLocation: job.locationText,
          coordinates: coords,
          icon: job.taskType.icon,
        ),
      );
    }
    return nearbyJobs;
  }

  Future<void> _openNearbyMap(
    PostgrestList items, {
    int? focusListingId,
  }) async {
    final nearbyItems = _toNearbyItems(items);
    final nearbyJobs = focusListingId == null
        ? _toNearbyJobItems(_farmJobs)
        : const <NearbyEquipmentItem>[];
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => NearbyEquipmentMapScreen(
          items: nearbyItems,
          jobItems: nearbyJobs,
          initialLocation: _nearbyLocation ?? padaroNearbyLocation.value,
          initialFocusedItemId: focusListingId,
          onLocationChanged: (selection) {
            if (!mounted) return;
            setState(() => _nearbyLocation = selection);
          },
          onSelectItem: (selected) {
            Navigator.of(context).pop();
            if (focusListingId != null && selected.id == focusListingId) {
              return;
            }
            final match = items.cast<Map<String, dynamic>?>().firstWhere(
              (row) => row?['listing_id'] == selected.id,
              orElse: () => null,
            );
            if (match != null) {
              _openProduct(match);
            }
          },
          onSelectJob: (selected) {
            Navigator.of(context).pop();
            final match = _farmJobs.cast<FarmJob?>().firstWhere(
              (job) => job?.jobId == selected.id,
              orElse: () => null,
            );
            if (match != null) {
              _openFarmJobDetails(match);
            }
          },
        ),
      ),
    );
  }

  Future<String?> _coverPhotoFor(int listingId) =>
      _coverPhotoFutures.putIfAbsent(
        listingId,
        () => loadListingCoverPhotoUrl(widget.client, listingId),
      );

  Future<void> _loadCategories() async {
    final categories = await loadActiveEquipmentCategories(widget.client);
    if (!mounted || categories.isEmpty) return;
    setState(() {
      _categories = categories;
    });
  }

  String get _selectedCategoryLabel {
    final selected = _categoryId;
    if (selected == null) return 'All categories';
    for (final category in _categories) {
      if (category['category_id'] == selected) {
        return category['category_name'] as String? ?? 'All categories';
      }
    }
    return 'All categories';
  }

  @override
  void dispose() {
    padaroNearbyLocation.removeListener(_onSharedNearbyLocationChanged);
    _searchDebounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onQueryChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      _refresh();
    });
  }

  Map<String, String> get _dateParams => {
    'mode': _mode,
    'start_on': _dates.start.toIso8601String().substring(0, 10),
    'end_on': _dates.end.toIso8601String().substring(0, 10),
  };

  Future<PostgrestList> _search() async {
    final items = await widget.client.rpc<PostgrestList>(
      'search_equipment_listings',
      params: {
        ..._dateParams,
        'search_text': _query.text,
        if (_categoryId != null) 'target_category_id': _categoryId,
      },
    );
    _latestItems = items;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
    return items;
  }

  bool get _hasActiveFilters =>
      _query.text.trim().isNotEmpty || _categoryId != null;

  void _clearFilters() {
    _searchDebounce?.cancel();
    _query.clear();
    setState(() {
      _categoryId = null;
      _results = _search();
    });
    _loadFarmJobs();
  }

  void _refresh() {
    setState(() {
      _results = _search();
    });
    _loadFarmJobs();
  }

  Future<void> _pullRefresh() async {
    final next = _search();
    setState(() {
      _coverPhotoFutures.clear();
      _results = next;
    });
    await Future.wait<void>([
      next.then((_) {}, onError: (_) {}),
      _loadFarmJobs(),
    ]);
  }

  Future<void> _loadFarmJobs() async {
    try {
      final raw = await widget.client.rpc(
        'browse_farm_jobs',
        params: {
          'search_text': _query.text.trim(),
          'target_task_type': null,
          'target_pay_unit': null,
          'from_date': null,
        },
      );
      if (!mounted) return;
      final jobs = (raw as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(FarmJob.fromMap)
          .toList();
      setState(() => _farmJobs = jobs);
    } catch (_) {
      // Explore keeps equipment browsing available even if jobs RPC is unavailable.
    }
  }

  Future<bool> _applyToFarmJob(FarmJob job, String note) async {
    if (_applyingJob) return false;
    setState(() => _applyingJob = true);
    try {
      await widget.client.rpc(
        'apply_to_farm_job',
        params: {
          'target_job_id': job.jobId,
          'application_note': note.trim().isEmpty ? null : note.trim(),
        },
      );
      if (!mounted) return false;
      setState(() => _applyingJob = false);
      await _loadFarmJobs();
      if (!mounted) return true;
      widget.onJobApplied?.call();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Application submitted.')));
      return true;
    } catch (_) {
      if (!mounted) return false;
      setState(() => _applyingJob = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not submit application. Try again.'),
        ),
      );
      return false;
    }
  }

  Future<void> _openFarmJobDetails(FarmJob job) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return FarmJobDetailSheet(
          job: job,
          isVerified: widget.isVerified,
          onVerifyId: () {
            Navigator.of(sheetContext).pop();
            widget.onVerifyId?.call();
          },
          onDirections: job.coordinates == null
              ? null
              : () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PickupDirectionsScreen(
                        pickup: job.coordinates!,
                        itemTitle: job.title,
                        pickupLandmark: job.locationText,
                        isOwnerPreview: job.isMine,
                      ),
                    ),
                  );
                },
          onApply: (note) async {
            final ok = await _applyToFarmJob(job, note);
            if (ok && sheetContext.mounted) {
              Navigator.of(sheetContext).pop();
            }
          },
          onOpenChat: job.myApplicationId == null
              ? null
              : () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => FarmJobChatScreen(
                        client: widget.client,
                        applicationId: job.myApplicationId!,
                        jobTitle: job.title,
                        counterpartName: job.posterName,
                        applicationStatus: job.myApplicationStatus,
                        paySummary: job.paySummary,
                        locationText: job.locationText,
                      ),
                    ),
                  );
                },
        );
      },
    );
  }

  Future<void> _chooseDates() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final dates = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
      initialDateRange: _dates.start.isBefore(today) ? null : _dates,
    );
    if (!mounted || dates == null) return;
    setState(() {
      _dates = dates;
      _results = _search();
    });
  }

  int get _days =>
      DateUtils.dateOnly(_dates.end)
          .difference(DateUtils.dateOnly(_dates.start))
          .inDays +
      1;

  Future<void> _openProduct(Map<String, dynamic> listing) async {
    final requested = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _ProductPage(
          client: widget.client,
          listing: listing,
          mode: _mode,
          initialDates: _dates,
          dateLabel: _dateLabel(context),
          days: _days,
          coverPhotoFuture: _coverPhotoFor(listing['listing_id'] as int),
          nearbyLocation: _nearbyLocation,
          onViewOnMap: PickupCoordinates.fromRow(listing) == null
              ? null
              : () => _openNearbyMap(
                  _latestItems.isNotEmpty ? _latestItems : [listing],
                  focusListingId: listing['listing_id'] as int,
                ),
          isVerified: widget.isVerified,
          hasIdDocument: widget.hasIdDocument,
          onVerifyId: widget.onVerifyId,
          submit: (selectedDates) =>
              _send(listing, overrideDates: selectedDates),
        ),
      ),
    );
    if (!mounted) return;
    if (requested == true) {
      if (widget.onRequestSent case final onRequestSent?) {
        onRequestSent();
        return;
      }
      Navigator.pop(context, true);
    } else {
      // The item may have been booked meanwhile; show fresh availability.
      _refresh();
    }
  }

  /// Sends the request. Returns an error message, or null on success.
  Future<String?> _send(
    Map<String, dynamic> listing, {
    DateTimeRange? overrideDates,
  }) async {
    try {
      final range = overrideDates ?? _dates;
      await widget.client.rpc<int>(
        'request_equipment_listing',
        params: {
          'mode': _mode,
          'start_on': range.start.toIso8601String().substring(0, 10),
          'end_on': range.end.toIso8601String().substring(0, 10),
          'target_listing': listing['listing_id'],
        },
      );
      return null;
    } on PostgrestException catch (error) {
      if (error.code == 'P0001') return error.message;
      if (error.code == '42501') {
        return 'Verify your ID before sending a request.';
      }
      return 'Could not send the request. Try again.';
    } catch (_) {
      return 'Could not send the request. Check your connection and try again.';
    }
  }

  DateTimeRange _weekendRange(DateTime today) {
    final daysUntilSaturday = (DateTime.saturday - today.weekday) % 7;
    final saturday = today.add(Duration(days: daysUntilSaturday));
    return DateTimeRange(
      start: saturday,
      end: saturday.add(const Duration(days: 1)),
    );
  }

  void _selectDateRange(DateTimeRange range) {
    if (DateUtils.isSameDay(_dates.start, range.start) &&
        DateUtils.isSameDay(_dates.end, range.end)) {
      return;
    }
    setState(() {
      _dates = range;
      _results = _search();
    });
  }

  String _dateLabel(BuildContext context) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    String fmt(DateTime d) =>
        '${weekdays[d.weekday - 1]}, ${months[d.month - 1]} ${d.day}';
    return DateUtils.isSameDay(_dates.start, _dates.end)
        ? fmt(_dates.start)
        : '${fmt(_dates.start)} – ${fmt(_dates.end)}';
  }

  String _bannerDateLabel() {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final start = _dates.start;
    final end = _dates.end;
    if (DateUtils.isSameDay(start, end)) {
      return '${weekdays[start.weekday - 1]}, ${months[start.month - 1]} ${start.day}';
    }
    if (start.month == end.month && start.year == end.year) {
      return '${months[start.month - 1]} ${start.day}–${end.day}';
    }
    return '${months[start.month - 1]} ${start.day} – ${months[end.month - 1]} ${end.day}';
  }

  void _showHowItWorks() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const steps = [
      (
        '1',
        'Pick & request',
        'Browse equipment near you, select your dates, and send a request. No charge today.',
      ),
      (
        '2',
        'Pay GCash deposit',
        'Once the owner approves, pay the refundable deposit and rental fee via PayMongo GCash or On-App Balance.',
      ),
      (
        '3',
        'Chat & pick up',
        'Message the owner in-app, check the pickup location, and collect the item.',
      ),
      (
        '4',
        'Return & build trust',
        'Return by 11:59 PM on your last booked day. Owners rate renters to keep the community safe.',
      ),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            PadaroSpace.lg,
            0,
            PadaroSpace.lg,
            PadaroSpace.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How PaDaro works',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: PadaroSpace.xs),
              Text(
                'Rent equipment, machinery, and vehicles from nearby owners in 4 simple steps.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: PadaroSpace.md),
              for (final (numLabel, title, body) in steps)
                Padding(
                  padding: const EdgeInsets.only(bottom: PadaroSpace.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          '$numLabel.',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: PadaroSpace.xs),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: PadaroSpace.xs),
                            Text(
                              body,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: PadaroSpace.xs),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: 48,
                ),
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Got it'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final today = DateUtils.dateOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final todayRange = DateTimeRange(start: today, end: today);
    final tomorrowRange = DateTimeRange(start: tomorrow, end: tomorrow);
    final weekendRange = _weekendRange(today);
    bool sameRange(DateTimeRange a, DateTimeRange b) =>
        DateUtils.isSameDay(a.start, b.start) &&
        DateUtils.isSameDay(a.end, b.end);

    final nearbyItems = _toNearbyItems(_latestItems);
    final pinnedCount = _nearbyLocation?.radiusKm == null
        ? nearbyItems.length
        : filterAndSortNearbyItems(
            nearbyItems,
            reference: _nearbyLocation!.coordinates,
            radiusKm: _nearbyLocation!.radiusKm,
          ).length;

    return Scaffold(
      appBar: widget.showBrandHeader
          ? null
          : ResidentAppBar(title: 'Explore', actions: widget.appBarActions),
      body: SafeArea(
        top: !widget.showBrandHeader,
        bottom: false,
        child: Stack(
          children: [
            RefreshIndicator(
              onRefresh: _pullRefresh,
              child: CustomScrollView(
                controller: widget.scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: PadaroExploreHero(
                      title: widget.showBrandHeader
                          ? padaroTimeGreeting(fullName: widget.greetingName)
                          : 'Equipment near you',
                      subtitle: 'Equipment, machinery & vehicles',
                      topInset: widget.showBrandHeader
                          ? MediaQuery.paddingOf(context).top
                          : 0,
                      backgroundArtAsset: widget.showBrandHeader
                          ? 'assets/art/home_farming_hero.png'
                          : null,
                      darkBackgroundArtAsset: widget.showBrandHeader
                          ? 'assets/art/home_farming_hero_dark.png'
                          : null,
                      topBar: widget.showBrandHeader
                          ? PadaroHeroTopBar(
                              mode: widget.roleMode,
                              onModeChanged: widget.onRoleModeChanged,
                              lendingBadgeCount: widget.lendingBadgeCount,
                              modeSwitchKey: widget.roleModeSwitchKey,
                              onShowGuide:
                                  widget.onShowGuide ?? _showHowItWorks,
                              actions: widget.appBarActions,
                              onArtwork: true,
                            )
                          : null,
                      locationChip: PadaroFilterChip(
                        label: _nearbyLocation == null
                            ? 'Near me'
                            : 'Near ${_nearbyLocation!.label}',
                        icon: Icons.location_on_outlined,
                        selected: _nearbyLocation != null,
                        onTap: _pickNearbyLocation,
                        onClear: _nearbyLocation == null
                            ? null
                            : () async {
                                await clearNearbyLocation();
                                if (mounted) {
                                  setState(() => _nearbyLocation = null);
                                }
                              },
                        clearTooltip: 'Clear location',
                      ),
                      searchBar: PadaroFloatingSearchBar(
                        key: widget.searchBarKey,
                        controller: _query,
                        hintText: 'Search equipment',
                        onChanged: _onQueryChanged,
                        onSubmitted: (_) {
                          _searchDebounce?.cancel();
                          _refresh();
                        },
                        onClear: () {
                          _searchDebounce?.cancel();
                          _query.clear();
                          _refresh();
                        },
                        onFilterTap: _chooseDates,
                        filterTooltip: 'Select rental dates',
                        hasActiveFilter: _hasActiveFilters,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      PadaroSpace.lg,
                      PadaroSpace.sm,
                      PadaroSpace.lg,
                      0,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: PadaroAvailabilityBanner(
                        headline: 'Daily equipment rentals',
                        detail:
                            '${_bannerDateLabel()} · $_days ${_days == 1 ? 'day' : 'days'}',
                        ctaLabel: 'Change dates',
                        onTapCta: _chooseDates,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      PadaroSpace.lg,
                      PadaroSpace.sm,
                      PadaroSpace.lg,
                      0,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: PadaroFilterBar(
                        key: widget.filterBarKey,
                        children: [
                          PadaroFilterChip(
                            label: 'Today',
                            icon: Icons.today_outlined,
                            selected: sameRange(_dates, todayRange),
                            onTap: () => _selectDateRange(todayRange),
                          ),
                          PadaroFilterChip(
                            label: 'Tomorrow',
                            icon: Icons.event_outlined,
                            selected: sameRange(_dates, tomorrowRange),
                            onTap: () => _selectDateRange(tomorrowRange),
                          ),
                          PadaroFilterChip(
                            label: 'Weekend',
                            icon: Icons.weekend_outlined,
                            selected: sameRange(_dates, weekendRange),
                            onTap: () => _selectDateRange(weekendRange),
                          ),
                          if (_categories.isNotEmpty)
                            PopupMenuButton<int>(
                              tooltip: 'Filter by category',
                              onSelected: (value) {
                                final next = value < 0 ? null : value;
                                if (_categoryId == next) return;
                                setState(() {
                                  _categoryId = next;
                                  _results = _search();
                                });
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem<int>(
                                  value: -1,
                                  child: Text('All categories'),
                                ),
                                for (final category in _categories)
                                  if (category['category_id'] case final int id)
                                    PopupMenuItem<int>(
                                      value: id,
                                      child: Text(
                                        category['category_name'] as String? ??
                                            'Other',
                                      ),
                                    ),
                              ],
                              child: Semantics(
                                button: true,
                                label:
                                    'Category filter: $_selectedCategoryLabel',
                                child: ExcludeSemantics(
                                  child: PadaroFilterChip(
                                    label: _selectedCategoryLabel,
                                    icon: Icons.category_outlined,
                                    trailingIcon:
                                        Icons.keyboard_arrow_down_rounded,
                                    selected: _categoryId != null,
                                  ),
                                ),
                              ),
                            ),
                          if (_categoryId != null || _nearbyLocation != null)
                            PadaroFilterChip(
                              label: 'Reset',
                              icon: Icons.refresh_rounded,
                              selected: false,
                              onTap: () async {
                                final hadCategory = _categoryId != null;
                                await clearNearbyLocation();
                                if (!mounted) return;
                                setState(() {
                                  _nearbyLocation = null;
                                  if (hadCategory) {
                                    _categoryId = null;
                                    _results = _search();
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.activeRequestsCount > 0 &&
                      widget.onOpenRequests != null)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        PadaroSpace.lg,
                        PadaroSpace.sm,
                        PadaroSpace.lg,
                        0,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Material(
                          color: colors.primaryContainer.withValues(
                            alpha: 0.55,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              PadaroRadius.lg,
                            ),
                            side: BorderSide(
                              color: colors.primary.withValues(alpha: 0.22),
                            ),
                          ),
                          child: InkWell(
                            onTap: widget.onOpenRequests,
                            borderRadius: BorderRadius.circular(
                              PadaroRadius.lg,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: PadaroSpace.lg,
                                vertical: PadaroSpace.md,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.receipt_long_rounded,
                                    size: 18,
                                    color: colors.primary,
                                  ),
                                  const SizedBox(width: PadaroSpace.sm),
                                  Expanded(
                                    child: Text(
                                      '${widget.activeRequestsCount} active ${widget.activeRequestsCount == 1 ? 'request' : 'requests'} · View handover pass',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: colors.onPrimaryContainer,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: PadaroSpace.xs),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 16,
                                    color: colors.primary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  FutureBuilder<PostgrestList>(
                    future: _results,
                    builder: (context, snapshot) {
                      final isLoading =
                          (snapshot.connectionState != ConnectionState.done &&
                              !snapshot.hasData) ||
                          (!snapshot.hasError && snapshot.data == null);
                      final Widget loadedSliver;
                      if (isLoading) {
                        loadedSliver = const SliverToBoxAdapter(
                          child: SizedBox.shrink(),
                        );
                      } else if (snapshot.hasError) {
                        loadedSliver = SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: PadaroSpace.xl,
                            ),
                            child: PadaroStateMessage(
                              key: const ValueKey('error'),
                              icon: Icons.cloud_off,
                              tone: PadaroTone.danger,
                              title: 'Could not load equipment',
                              message: 'Check your connection and try again.',
                              actionLabel: 'Retry',
                              onAction: _refresh,
                            ),
                          ),
                        );
                      } else {
                        final items = snapshot.requireData;
                        if (items.isEmpty) {
                          loadedSliver = SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: PadaroSpace.xl,
                              ),
                              child: PadaroStateMessage(
                                key: const ValueKey('empty'),
                                icon: Icons.search_off,
                                title: _hasActiveFilters
                                    ? 'No matching equipment'
                                    : 'Nothing available',
                                message: _hasActiveFilters
                                    ? 'No available equipment matches your current search or category filter.'
                                    : 'No other owners have equipment available for these dates. Your own listings are in the Listings tab.',
                                actionLabel: _hasActiveFilters
                                    ? 'Clear filters'
                                    : 'Change dates',
                                onAction: _hasActiveFilters
                                    ? _clearFilters
                                    : _chooseDates,
                              ),
                            ),
                          );
                        } else {
                          loadedSliver = _resultsSlivers(context, items);
                        }
                      }
                      return PadaroSliverSkeletonHandover(
                        loading: isLoading,
                        skeleton: const PadaroSkeletonGrid(
                          key: ValueKey('loading'),
                        ),
                        sliver: loadedSliver,
                      );
                    },
                  ),
                  if (_farmJobs.isNotEmpty) _farmJobsSliver(context),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height:
                          PadaroFloatingNavBar.scrollClearance(context) + 64,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: (widget.showBrandHeader && !widget.isVerified)
                  ? PadaroSpace.md
                  : MediaQuery.paddingOf(context).bottom + PadaroSpace.md,
              child: Center(
                child: PadaroFloatingMapButton(
                  count: pinnedCount > 0 ? pinnedCount : null,
                  onTap: () => _openNearbyMap(_latestItems),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _farmJobsSliver(BuildContext context) {
    final theme = Theme.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final cardHeight =
        186.0 + (textScale > 1.0 ? (textScale - 1.0) * 96.0 : 0.0);
    final previewJobs = _farmJobs.take(6).toList();
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            PadaroSpace.lg,
            PadaroSpace.sm,
            PadaroSpace.lg,
            PadaroSpace.xs,
          ),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Farm jobs near you',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.onOpenJobs != null)
                  TextButton(
                    onPressed: widget.onOpenJobs,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('See all'),
                  ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: cardHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: PadaroSpace.lg,
                vertical: PadaroSpace.xs,
              ),
              itemCount: previewJobs.length,
              separatorBuilder: (_, _) => const SizedBox(width: PadaroSpace.md),
              itemBuilder: (context, index) {
                final job = previewJobs[index];
                return FarmJobExploreCard(
                  job: job,
                  onTap: () => _openFarmJobDetails(job),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _resultsSlivers(BuildContext context, PostgrestList items) {
    _latestItems = items;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final cardExtent =
        296.0 + (textScale > 1.0 ? (textScale - 1.0) * 124.0 : 0.0);

    final nearby = _nearbyLocation;
    final distances = <int, double>{};
    var displayItems = items;
    if (nearby != null) {
      final pinned = <Map<String, dynamic>>[];
      final unpinned = <Map<String, dynamic>>[];
      final maxMeters = nearby.radiusKm != null
          ? nearby.radiusKm! * 1000.0
          : null;
      for (final item in items) {
        final coords = PickupCoordinates.fromRow(item);
        if (coords != null) {
          final meters = distanceMetersBetween(nearby.coordinates, coords);
          if (maxMeters != null && meters > maxMeters) continue;
          distances[item['listing_id'] as int] = meters;
          pinned.add(item);
        } else {
          unpinned.add(item);
        }
      }
      pinned.sort((a, b) {
        final da = distances[a['listing_id'] as int] ?? 0;
        final db = distances[b['listing_id'] as int] ?? 0;
        return da.compareTo(db);
      });
      displayItems = [...pinned, ...unpinned];
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            PadaroSpace.lg,
            PadaroSpace.md,
            PadaroSpace.lg,
            PadaroSpace.xs,
          ),
          sliver: SliverToBoxAdapter(
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: PadaroSpace.sm,
                runSpacing: PadaroSpace.xs,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Available equipment',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${displayItems.length} ${displayItems.length == 1 ? 'item' : 'items'}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (displayItems.isEmpty && nearby?.radiusKm != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: PadaroSpace.xl),
              child: PadaroStateMessage(
                icon: Icons.location_off_outlined,
                title: 'No equipment within ${nearby!.radiusKm!.round()} km',
                message: 'Try expanding your radius or clearing the location filter.',
                actionLabel: 'Show all areas',
                onAction: () async {
                  final next = nearby.copyWith(clearRadius: true);
                  await saveNearbyLocation(next);
                  if (mounted) setState(() => _nearbyLocation = next);
                },
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              PadaroSpace.lg,
              PadaroSpace.sm,
              PadaroSpace.lg,
              PadaroSpace.xl,
            ),
            sliver: SliverGrid.builder(
              addAutomaticKeepAlives: false,
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 240,
                mainAxisSpacing: PadaroSpace.md,
                crossAxisSpacing: PadaroSpace.md,
                mainAxisExtent: cardExtent,
              ),
              itemCount: displayItems.length,
              itemBuilder: (context, index) => PadaroFadeSlideIn(
                index: index,
                child: PadaroPressScale(
                  child: _ProductCard(
                    item: displayItems[index],
                    photoFuture: _coverPhotoFor(
                      displayItems[index]['listing_id'] as int,
                    ),
                    distanceMeters:
                        distances[displayItems[index]['listing_id'] as int],
                    onOpen: () => _openProduct(displayItems[index]),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

String _price(Map<String, dynamic> item) {
  final rate = item['rental_rate'];
  if (rate == null) return 'Rate TBD';
  final value = rate as num;
  return '₱${value.toStringAsFixed(value % 1 == 0 ? 0 : 2)}';
}

/// A tile that renders the listing's cover photo when available, or falls back
/// to a tinted background with an icon guessed from the item name.
class _ProductThumb extends StatelessWidget {
  const _ProductThumb({
    required this.name,
    required this.id,
    this.size = 34,
    this.photoFuture,
  });

  final String name;
  final int id;
  final double size;
  final Future<String?>? photoFuture;

  static IconData iconFor(String name) {
    final text = name.toLowerCase();
    for (final (words, icon) in const [
      (
        [
          'tractor',
          'harvester',
          'kuliglig',
          'tiller',
          'plow',
          'thresher',
          'rice mill',
        ],
        Icons.agriculture_outlined,
      ),
      (
        [
          'excavator',
          'backhoe',
          'loader',
          'bulldozer',
          'mixer',
          'compactor',
          'welder',
          'welding',
        ],
        Icons.construction_outlined,
      ),
      (
        ['truck', 'van', 'pickup', 'trailer', 'hauling', 'dump'],
        Icons.local_shipping_outlined,
      ),
      (['generator', 'kva', 'compressor', 'power'], Icons.bolt_outlined),
      (['pump', 'irrigation', 'sprayer', 'blower'], Icons.water_drop_outlined),
    ]) {
      if (words.any(text.contains)) return icon;
    }
    return Icons.agriculture_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tones = [
      (colors.primaryContainer, colors.onPrimaryContainer),
      (colors.secondaryContainer, colors.onSecondaryContainer),
      (colors.tertiaryContainer, colors.onTertiaryContainer),
    ];
    final (background, foreground) = tones[id % tones.length];
    final placeholder = ExcludeSemantics(
      child: ColoredBox(
        color: background,
        child: Center(
          child: Container(
            width: size * 1.9,
            height: size * 1.9,
            decoration: BoxDecoration(
              color: colors.surface.withValues(alpha: 0.72),
              shape: BoxShape.circle,
            ),
            child: Icon(iconFor(name), size: size, color: foreground),
          ),
        ),
      ),
    );
    return Hero(
      tag: 'listing-$id',
      child: photoFuture == null
          ? placeholder
          : FutureBuilder<String?>(
              future: photoFuture,
              builder: (context, snapshot) {
                final loading =
                    snapshot.connectionState != ConnectionState.done;
                final url = snapshot.data;
                final Widget content;
                if (loading) {
                  content = const SizedBox.shrink();
                } else if (url == null || url.isEmpty) {
                  content = placeholder;
                } else {
                  final cacheWidth =
                      (240 * MediaQuery.devicePixelRatioOf(context))
                          .round()
                          .clamp(240, 720);
                  content = ExcludeSemantics(
                    child: Image.network(
                      url,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      cacheWidth: cacheWidth,
                      loadingBuilder: (context, child, progress) =>
                          PadaroSkeletonHandover.fill(
                            loading: progress != null,
                            skeleton: const PadaroSkeletonImage(),
                            child: child,
                          ),
                      errorBuilder: (context, error, stack) => placeholder,
                    ),
                  );
                }
                return PadaroSkeletonHandover.fill(
                  loading: loading,
                  skeleton: const PadaroSkeletonImage(),
                  child: content,
                );
              },
            ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.item,
    this.photoFuture,
    this.distanceMeters,
    required this.onOpen,
  });

  final Map<String, dynamic> item;
  final Future<String?>? photoFuture;
  final double? distanceMeters;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = item['item_name'] as String;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PadaroRadius.lg),
          boxShadow: PadaroShadows.card(colors),
        ),
        child: Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 148,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _ProductThumb(
                        name: name,
                        id: item['listing_id'] as int,
                        photoFuture: photoFuture,
                      ),
                      Positioned(
                        right: PadaroSpace.sm,
                        top: PadaroSpace.sm,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: PadaroSpace.sm,
                            vertical: PadaroSpace.xs,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface.withValues(alpha: 0.96),
                            borderRadius: BorderRadius.circular(
                              PadaroRadius.sm,
                            ),
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_user_rounded,
                                size: 11,
                                color: PadaroStatusColors.of(context)
                                    .foreground[PadaroTone.success],
                              ),
                              const SizedBox(width: PadaroSpace.xs),
                              Text(
                                'Verified',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: PadaroStatusColors.of(context)
                                      .foreground[PadaroTone.success],
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(PadaroSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: PadaroSpace.xs),
                        Text.rich(
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          TextSpan(
                            text: _price(item),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                            children: [
                              TextSpan(
                                text: ' / day',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: PadaroSpace.xs),
                        Text(
                          [
                            if (distanceMeters case final meters?)
                              '${formatNearbyDistance(meters)} away',
                            if (item['deposit_amount'] case final num dep)
                              '₱${dep.toStringAsFixed(dep % 1 == 0 ? 0 : 2)} deposit'
                            else
                              '₱100 deposit',
                            if ((item['pickup_location'] as String?)?.trim()
                                case final String loc when loc.isNotEmpty)
                              loc,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'View details',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: PadaroSpace.xs),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: colors.primary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The product page: photos, price, how borrowing works, and a sticky
/// request bar. Requests go through a review sheet before they are sent.
class _ProductPage extends StatefulWidget {
  const _ProductPage({
    required this.client,
    required this.listing,
    required this.mode,
    this.initialDates,
    required this.dateLabel,
    required this.days,
    this.coverPhotoFuture,
    this.nearbyLocation,
    this.onViewOnMap,
    this.isVerified = true,
    this.hasIdDocument = true,
    this.onVerifyId,
    required this.submit,
  });

  final SupabaseClient client;
  final Map<String, dynamic> listing;
  final String mode;
  final DateTimeRange? initialDates;
  final String dateLabel;
  final int days;
  final Future<String?>? coverPhotoFuture;
  final NearbyLocationSelection? nearbyLocation;
  final VoidCallback? onViewOnMap;
  final bool isVerified;
  final bool hasIdDocument;
  final VoidCallback? onVerifyId;
  final Future<String?> Function(DateTimeRange? selectedDates) submit;

  @override
  State<_ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<_ProductPage> {
  final _scroll = ScrollController();
  late DateTimeRange _selectedDates;
  bool _customDatesChosen = false;
  bool _showBarTitle = false;
  bool _openingReview = false;
  bool _sending = false;
  bool _sent = false;
  String? _error;
  int _shake = 0;

  @override
  void initState() {
    super.initState();
    final today = DateUtils.dateOnly(DateTime.now());
    _selectedDates =
        widget.initialDates ??
        DateTimeRange(
          start: today,
          end: today.add(Duration(days: (widget.days - 1).clamp(0, 30))),
        );
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final show = _scroll.hasClients && _scroll.offset > 120;
    if (show != _showBarTitle) {
      setState(() => _showBarTitle = show);
    }
  }

  bool get _rent => true;
  String get _name => widget.listing['item_name'] as String;

  int get _activeDays => _customDatesChosen
      ? DateUtils.dateOnly(_selectedDates.end)
                .difference(DateUtils.dateOnly(_selectedDates.start))
                .inDays +
            1
      : widget.days;

  bool get _startsToday =>
      DateUtils.isSameDay(_selectedDates.start, DateTime.now());

  String _activeDateLabel(BuildContext context) {
    if (!_customDatesChosen) return widget.dateLabel;
    final format = MaterialLocalizations.of(context).formatMediumDate;
    final start = format(_selectedDates.start);
    if (DateUtils.isSameDay(_selectedDates.start, _selectedDates.end)) {
      return start;
    }
    return '$start – ${format(_selectedDates.end)}';
  }

  void _setStartNow() {
    final today = DateUtils.dateOnly(DateTime.now());
    final span = (_activeDays - 1).clamp(0, 30);
    setState(() {
      _selectedDates = DateTimeRange(
        start: today,
        end: today.add(Duration(days: span)),
      );
      _customDatesChosen = true;
    });
  }

  Future<void> _pickStartLater() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      initialDate: _startsToday
          ? today.add(const Duration(days: 1))
          : _selectedDates.start,
    );
    if (picked == null || !mounted) return;
    final span = (_activeDays - 1).clamp(0, 30);
    setState(() {
      _selectedDates = DateTimeRange(
        start: picked,
        end: picked.add(Duration(days: span)),
      );
      _customDatesChosen = true;
    });
  }

  void _setDurationDays(int days) {
    final start = DateUtils.dateOnly(_selectedDates.start);
    setState(() {
      _selectedDates = DateTimeRange(
        start: start,
        end: start.add(Duration(days: (days - 1).clamp(0, 30))),
      );
      _customDatesChosen = true;
    });
  }

  String? get _total {
    final rate = widget.listing['rental_rate'];
    if (!_rent || rate == null) return null;
    final total = (rate as num) * _activeDays;
    return '₱${total.toStringAsFixed(total % 1 == 0 ? 0 : 2)}';
  }

  Future<void> _review() async {
    if (_sending || _openingReview) return;
    setState(() => _openingReview = true);
    bool? confirm;
    try {
      confirm = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => _ReviewSheet(
          name: _name,
          dateLabel: _activeDateLabel(context),
          days: _activeDays,
          rent: _rent,
          price: _rent ? '${_price(widget.listing)} per day' : null,
          total: _total,
          depositAmount: (widget.listing['deposit_amount'] as num?) ?? 100,
        ),
      );
    } finally {
      if (mounted) setState(() => _openingReview = false);
    }
    if (!mounted || confirm != true) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final error = await widget.submit(
      _customDatesChosen ? _selectedDates : null,
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _sent = error == null;
      _error = error;
      if (error != null) _shake++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);
    final id = widget.listing['listing_id'] as int;
    return PopScope(
      canPop: !_sending && !_sent,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_sending && _sent) {
          Navigator.pop(context, true);
        }
      },
      child: Scaffold(
        body: AnimatedSwitcher(
          duration: PadaroMotion.of(context, PadaroMotion.slow),
          child: _sent
              ? _success(context)
              : CustomScrollView(
                  key: const ValueKey('details'),
                  controller: _scroll,
                  slivers: [
                    SliverAppBar(
                      pinned: true,
                      expandedHeight: 224,
                      backgroundColor: forest,
                      foregroundColor: Colors.white,
                      leadingWidth: 64,
                      leading: Center(
                        child: Semantics(
                          button: true,
                          label: MaterialLocalizations.of(context)
                              .backButtonTooltip,
                          excludeSemantics: true,
                          child: Tooltip(
                            message: MaterialLocalizations.of(context)
                                .backButtonTooltip,
                            child: InkWell(
                              onTap: _sending
                                  ? null
                                  : () => Navigator.of(context).maybePop(),
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.58),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.28),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      title: ExcludeSemantics(
                        excluding: !_showBarTitle,
                        child: AnimatedOpacity(
                          opacity: _showBarTitle ? 1 : 0,
                          duration: PadaroMotion.of(
                            context,
                            PadaroMotion.quick,
                          ),
                          child: Text(
                            _name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      flexibleSpace: FlexibleSpaceBar(
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            _ProductThumb(
                              name: _name,
                              id: id,
                              size: 54,
                              photoFuture: widget.coverPhotoFuture,
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: -1,
                              height: 22,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: theme.scaffoldBackgroundColor,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(PadaroRadius.xl),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          PadaroSpace.lg,
                          PadaroSpace.xs,
                          PadaroSpace.lg,
                          PadaroSpace.xl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            PadaroFadeSlideIn(
                              child: Text(
                                _name,
                                style: theme.textTheme.headlineSmall,
                              ),
                            ),
                            const SizedBox(height: PadaroSpace.sm),
                            PadaroFadeSlideIn(
                              index: 1,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text.rich(
                                    TextSpan(
                                      text: _rent
                                          ? _price(widget.listing)
                                          : 'Rental',
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            color: colors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                      children: [
                                        if (_rent)
                                          TextSpan(
                                            text: ' per day',
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                                  color:
                                                      colors.onSurfaceVariant,
                                                ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: PadaroSpace.sm),
                                  Wrap(
                                    spacing: PadaroSpace.sm,
                                    runSpacing: PadaroSpace.xs,
                                    children: [
                                      PadaroStatusChip(
                                        label:
                                            ((widget.listing['owner_name']
                                                        as String?)
                                                    ?.trim()
                                                    .isNotEmpty ??
                                                false)
                                            ? '${(widget.listing['owner_name'] as String).trim()} · Verified owner'
                                            : 'Verified owner',
                                        tone: PadaroTone.success,
                                        icon: Icons.verified_user_outlined,
                                      ),
                                      if ((widget.listing['category_name']
                                                  as String?)
                                              ?.trim()
                                          case final String category
                                          when category.isNotEmpty)
                                        PadaroStatusChip(
                                          label: category,
                                          tone: PadaroTone.neutral,
                                          icon: Icons.category_outlined,
                                        ),
                                      PadaroStatusChip(
                                        label: 'Available ${widget.dateLabel}',
                                        tone: PadaroTone.neutral,
                                        icon: Icons.event_available_outlined,
                                      ),
                                      if ((widget.listing['pickup_location']
                                                  as String?)
                                              ?.trim()
                                          case final String pickup
                                          when pickup.isNotEmpty)
                                        PadaroStatusChip(
                                          label: 'Pickup: $pickup',
                                          tone: PadaroTone.neutral,
                                          icon: Icons.location_on_outlined,
                                        ),
                                      if (widget.listing['deposit_amount']
                                          case final num deposit)
                                        PadaroStatusChip(
                                          label:
                                              'Deposit: ₱${deposit.toStringAsFixed(deposit % 1 == 0 ? 0 : 2)} (GCash)',
                                          tone: PadaroTone.neutral,
                                          icon: Icons.shield_outlined,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: PadaroSpace.md),
                            ListingPhotos(client: widget.client, listingId: id),
                            PadaroFadeSlideIn(
                              index: 2,
                              child: Text(
                                widget.listing['description'] as String,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  height: 1.55,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (PickupCoordinates.fromRow(widget.listing)
                                case final coords?) ...[
                              const SizedBox(height: PadaroSpace.md),
                              Container(
                                padding: const EdgeInsets.all(PadaroSpace.md),
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(
                                    PadaroRadius.lg,
                                  ),
                                  border: Border.all(
                                    color: colors.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: colors.primaryContainer,
                                        borderRadius: BorderRadius.circular(
                                          PadaroRadius.md,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.pin_drop_rounded,
                                        color: colors.primary,
                                      ),
                                    ),
                                    const SizedBox(width: PadaroSpace.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Pickup location',
                                            style: theme.textTheme.labelLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          Text(
                                            [
                                              if ((widget.listing['pickup_location']
                                                          as String?)
                                                      ?.trim()
                                                  case final loc?
                                                  when loc.isNotEmpty)
                                                loc
                                              else
                                                'Pinned on map',
                                              if (widget.nearbyLocation
                                                  case final nearby?)
                                                '${formatNearbyDistance(distanceMetersBetween(nearby.coordinates, coords))} away',
                                            ].join(' · '),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color:
                                                      colors.onSurfaceVariant,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: PadaroSpace.sm),
                                    OutlinedButton.icon(
                                      onPressed:
                                          widget.onViewOnMap ??
                                          () {
                                            Navigator.of(context).push<void>(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    NearbyEquipmentMapScreen(
                                                      items: [
                                                        NearbyEquipmentItem(
                                                          id: id,
                                                          title: _name,
                                                          priceLabel: _price(
                                                            widget.listing,
                                                          ),
                                                          category:
                                                              widget.listing['category_name']
                                                                  as String?,
                                                          pickupLocation:
                                                              widget.listing['pickup_location']
                                                                  as String?,
                                                          coordinates: coords,
                                                          photoUrlFuture: widget
                                                              .coverPhotoFuture,
                                                        ),
                                                      ],
                                                      initialLocation:
                                                          widget
                                                              .nearbyLocation ??
                                                          padaroNearbyLocation
                                                              .value,
                                                      initialFocusedItemId: id,
                                                    ),
                                              ),
                                            );
                                          },
                                      icon: const Icon(
                                        Icons.map_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('View on map'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const PadaroSectionHeader('When & how long'),
                            Container(
                              padding: const EdgeInsets.all(PadaroSpace.lg),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(
                                  PadaroRadius.lg,
                                ),
                                border: Border.all(
                                  color: colors.outlineVariant,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(
                                      PadaroSpace.xs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerLow,
                                      borderRadius: BorderRadius.circular(
                                        PadaroRadius.pill,
                                      ),
                                      border: Border.all(
                                        color: colors.outlineVariant,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: _ScheduleSegmentButton(
                                            label: 'Now (today)',
                                            icon: Icons.bolt_rounded,
                                            selected: _startsToday,
                                            onTap: _sending
                                                ? null
                                                : _setStartNow,
                                          ),
                                        ),
                                        const SizedBox(width: PadaroSpace.xs),
                                        Expanded(
                                          child: _ScheduleSegmentButton(
                                            label: _startsToday
                                                ? 'Pick date'
                                                : MaterialLocalizations.of(
                                                    context,
                                                  ).formatShortMonthDay(
                                                    _selectedDates.start,
                                                  ),
                                            icon: Icons.calendar_today_rounded,
                                            selected: !_startsToday,
                                            onTap: _sending
                                                ? null
                                                : _pickStartLater,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: PadaroSpace.md),
                                  Row(
                                    children: [
                                      for (final (i, d) in [
                                        1,
                                        2,
                                        3,
                                        7,
                                      ].indexed) ...[
                                        if (i > 0)
                                          const SizedBox(width: PadaroSpace.sm),
                                        Expanded(
                                          child: _DurationChipButton(
                                            label: d == 7
                                                ? '7 days'
                                                : '$d ${d == 1 ? 'day' : 'days'}',
                                            selected: _activeDays == d,
                                            onTap: _sending
                                                ? null
                                                : () => _setDurationDays(d),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: PadaroSpace.md),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.format_list_numbered_rounded,
                                        size: 14,
                                        color: colors.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: PadaroSpace.sm),
                                      Expanded(
                                        child: Text(
                                          'Reviewed first-come, first-served by the owner.',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const PadaroSectionHeader('How handover works'),
                            Container(
                              padding: const EdgeInsets.all(PadaroSpace.lg),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(
                                  PadaroRadius.lg,
                                ),
                                border: Border.all(
                                  color: colors.outlineVariant,
                                ),
                              ),
                              child: Column(
                                children: [
                                  for (final (index, (icon, text)) in [
                                    (
                                      Icons.send_outlined,
                                      'Send your request — no payment needed today.',
                                    ),
                                    (
                                      Icons.verified_outlined,
                                      'Owner confirms your dates, usually the same day.',
                                    ),
                                    (
                                      Icons.payments_outlined,
                                      _rent
                                          ? 'After approval, pay the refundable deposit, rental fee, and 5% platform fee via PayMongo GCash to unlock pickup.'
                                          : 'After approval, pay the refundable security deposit via PayMongo GCash to unlock pickup.',
                                    ),
                                    (
                                      Icons.assignment_return_outlined,
                                      'Return by 11:59 PM on your last booked day.',
                                    ),
                                  ].indexed)
                                    Padding(
                                      padding: EdgeInsets.only(
                                        bottom: index < 3 ? PadaroSpace.md : 0,
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 32,
                                            height: 32,
                                            decoration: BoxDecoration(
                                              color: colors.primaryContainer,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    PadaroRadius.sm,
                                                  ),
                                            ),
                                            child: Icon(
                                              icon,
                                              size: 18,
                                              color: colors.onPrimaryContainer,
                                            ),
                                          ),
                                          const SizedBox(width: PadaroSpace.md),
                                          Expanded(
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                top: PadaroSpace.sm,
                                              ),
                                              child: Text(
                                                text,
                                                style:
                                                    theme.textTheme.bodyMedium,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        bottomNavigationBar: _sent
            ? null
            : ResidentBarSurface(
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      PadaroSpace.lg,
                      PadaroSpace.md,
                      PadaroSpace.lg,
                      PadaroSpace.md,
                    ),
                    child: PadaroShake(
                      trigger: _shake,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AnimatedSize(
                            duration: PadaroMotion.of(
                              context,
                              PadaroMotion.medium,
                            ),
                            child: _error == null
                                ? const SizedBox(width: double.infinity)
                                : Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: PadaroSpace.sm,
                                    ),
                                    child: PadaroErrorBanner(message: _error!),
                                  ),
                          ),
                          Row(
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 15,
                                color: colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: PadaroSpace.sm),
                              Expanded(
                                child: Text(
                                  '$_activeDays ${_activeDays == 1 ? 'day' : 'days'} · ${_activeDateLabel(context)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: PadaroSpace.sm),
                              Text(
                                _total ?? 'Rate TBD',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: PadaroSpace.sm),
                          if (!widget.isVerified) ...[
                            Container(
                              padding: const EdgeInsets.all(PadaroSpace.md),
                              decoration: BoxDecoration(
                                color: status.background[PadaroTone.attention],
                                borderRadius: BorderRadius.circular(
                                  PadaroRadius.sm,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.verified_user_outlined,
                                    size: 16,
                                    color:
                                        status.foreground[PadaroTone.attention],
                                  ),
                                  const SizedBox(width: PadaroSpace.sm),
                                  Expanded(
                                    child: Text(
                                      widget.hasIdDocument
                                          ? 'Your ID is under admin review. Requests unlock once approved.'
                                          : 'Verify your ID before requesting equipment.',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color:
                                                status.foreground[PadaroTone
                                                    .attention],
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: PadaroSpace.sm),
                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: PadaroControlHeight.standard,
                              ),
                              child: FilledButton.icon(
                                onPressed: widget.onVerifyId == null
                                    ? null
                                    : () {
                                        Navigator.pop(context, false);
                                        widget.onVerifyId!();
                                      },
                                icon: const Icon(Icons.verified_user_outlined),
                                label: Text(
                                  widget.onVerifyId == null
                                      ? 'Verification required'
                                      : (widget.hasIdDocument
                                            ? 'Update ID'
                                            : 'Upload ID'),
                                ),
                              ),
                            ),
                          ] else ...[
                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: PadaroControlHeight.standard,
                              ),
                              child: FilledButton(
                                onPressed: _sending || _openingReview
                                    ? null
                                    : _review,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_sending) ...[
                                      const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                        ),
                                      ),
                                      const SizedBox(width: PadaroSpace.sm),
                                    ],
                                    Flexible(
                                      child: Text(
                                        _sending
                                            ? 'Sending…'
                                            : _rent
                                            ? (_total != null
                                                  ? 'Request · $_total'
                                                  : 'Request to rent')
                                            : 'Request to rent',
                                        maxLines: 2,
                                        textAlign: TextAlign.center,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: PadaroSpace.sm),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Icon(
                                    Icons.shield_outlined,
                                    size: 14,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: PadaroSpace.sm),
                                Expanded(
                                  child: Text(
                                    _rent
                                        ? switch (widget
                                              .listing['deposit_amount']) {
                                            final num dep =>
                                              'No charge today · +₱${dep.toStringAsFixed(dep % 1 == 0 ? 0 : 2)} refundable deposit & 5% fee via PayMongo GCash after approval',
                                            _ => 'No charge today · Pay deposit & rental via PayMongo GCash after approval',
                                          }
                                        : 'No charge today · Owner confirms first · Deposit & rental due after approval',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _success(BuildContext context) => Center(
    key: const ValueKey('sent'),
    child: Padding(
      padding: const EdgeInsets.all(PadaroSpace.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PadaroSuccessCheck(size: 96),
            const SizedBox(height: PadaroSpace.xl),
            Semantics(
              liveRegion: true,
              child: Text(
                'Request sent!',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: PadaroSpace.sm),
            Text(
              'We sent your request for $_name to the owner. You will see it '
              'in My requests while it waits for approval.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: PadaroSpace.xl),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('View my requests'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The checkout-style summary shown before a request is sent.
class _ReviewSheet extends StatelessWidget {
  const _ReviewSheet({
    required this.name,
    required this.dateLabel,
    required this.days,
    required this.rent,
    required this.price,
    required this.total,
    this.depositAmount = 100,
  });

  final String name;
  final String dateLabel;
  final int days;
  final bool rent;
  final String? price;
  final String? total;
  final num depositAmount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final stackFields = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    Widget row(String label, String value, {bool strong = false}) {
      final valueStyle = strong
          ? theme.textTheme.titleMedium?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w700,
              height: 1.3,
              fontFeatures: const [FontFeature.tabularFigures()],
            )
          : theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w600,
              height: 1.3,
              fontFeatures: const [FontFeature.tabularFigures()],
            );
      final labelStyle = theme.textTheme.bodyMedium?.copyWith(
        color: colors.onSurfaceVariant,
        height: 1.3,
      );
      if (stackFields) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: PadaroSpace.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: labelStyle),
              const SizedBox(height: PadaroSpace.xs),
              Text(value, style: valueStyle),
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: PadaroSpace.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: Text(label, style: labelStyle)),
            const SizedBox(width: PadaroSpace.md),
            Expanded(
              flex: 3,
              child: Text(value, textAlign: TextAlign.end, style: valueStyle),
            ),
          ],
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          PadaroSpace.xl,
          0,
          PadaroSpace.xl,
          PadaroSpace.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Review your request', style: theme.textTheme.titleLarge),
            const SizedBox(height: PadaroSpace.md),
            Container(
              padding: const EdgeInsets.all(PadaroSpace.lg),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(PadaroRadius.lg),
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  row('Item', name),
                  row('Type', 'Rental'),
                  row(
                    'Dates',
                    '$dateLabel ($days ${days == 1 ? 'day' : 'days'})',
                  ),
                  if (price case final price?) row('Rate', price),
                  row(
                    'Refundable deposit',
                    '₱${depositAmount.toStringAsFixed(depositAmount % 1 == 0 ? 0 : 2)}',
                  ),
                  Divider(height: PadaroSpace.lg, color: colors.outlineVariant),
                  if (rent) ...[
                    row('Due today', '₱0'),
                    row('Estimated rental', total ?? '₱0', strong: true),
                  ] else
                    row('Due today', '₱0', strong: true),
                ],
              ),
            ),
            const SizedBox(height: PadaroSpace.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: PadaroSpace.sm),
                Expanded(
                  child: Text(
                    rent
                        ? 'No payment needed today. Once approved, pay the refundable deposit, rental fee, and 5% platform fee (min ₱10) via PayMongo GCash. Deposit deducts per active day; midway cancellation refunds remaining balance minus a cancellation charge.'
                        : 'No payment needed today. Once approved, settle the refundable GCash deposit to unlock pickup. Midway cancellation refunds unused balance minus a cancellation charge.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: PadaroSpace.lg),
            LayoutBuilder(
              builder: (context, constraints) {
                final stackActions =
                    MediaQuery.textScalerOf(context).scale(1) >= 1.35 ||
                    constraints.maxWidth < 300;
                final cancelButton = OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                );
                final sendButton = FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Send request'),
                );
                if (stackActions) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      sendButton,
                      const SizedBox(height: PadaroSpace.sm),
                      cancelButton,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: cancelButton),
                    const SizedBox(width: PadaroSpace.md),
                    Expanded(child: sendButton),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleSegmentButton extends StatelessWidget {
  const _ScheduleSegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fg = selected ? colors.onPrimary : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(PadaroRadius.pill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(PadaroRadius.pill),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PadaroSpace.sm,
              vertical: PadaroSpace.md,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: PadaroSpace.sm),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: fg,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DurationChipButton extends StatelessWidget {
  const _DurationChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.primaryContainer : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PadaroRadius.md),
          side: BorderSide(
            color: selected
                ? colors.primary.withValues(alpha: 0.45)
                : colors.outlineVariant,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(PadaroRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PadaroSpace.xs,
              vertical: PadaroSpace.md,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                color: selected ? colors.onPrimaryContainer : colors.onSurface,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
