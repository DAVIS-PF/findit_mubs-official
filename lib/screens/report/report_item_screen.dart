import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../../providers/auth_provider.dart';
import '../../providers/items_provider.dart';
import '../../utils/app_theme.dart';
import '../../utils/constants.dart';
import '../../widgets/custom_text_field.dart';
import 'package:geolocator/geolocator.dart';
import '../../services/location_service.dart';
import '../../models/location_model.dart';

class ReportItemScreen extends StatefulWidget {
  const ReportItemScreen({super.key});

  @override
  State<ReportItemScreen> createState() => _ReportItemScreenState();
}

class _ReportItemScreenState extends State<ReportItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _contactController = TextEditingController();
  
  String _selectedStatus = AppConstants.statusLost;
  String _selectedCategory = AppConstants.itemCategories[0];
  XFile? _selectedImage;
  final ImagePicker _picker = ImagePicker();
  final LocationService _locationService = LocationService();
  LocationModel? _geoLocation;
  bool _isLoadingLocation = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );

      if (image != null) {
        setState(() {
          _selectedImage = image;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to pick image: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Camera'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLoadingLocation = true);

    try {
      // 1. Check permissions — may throw LocationPermissionDeniedException
      bool hasPermission;
      try {
        hasPermission = await _locationService.checkPermissions();
      } on LocationPermissionDeniedException {
        // Permanently denied — offer to open app settings
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                  'Location permission permanently denied. Open Settings to allow it.'),
              backgroundColor: AppTheme.errorColor,
              duration: const Duration(seconds: 6),
              action: SnackBarAction(
                label: 'Open Settings',
                textColor: Colors.white,
                onPressed: Geolocator.openAppSettings,
              ),
            ),
          );
        }
        setState(() => _isLoadingLocation = false);
        return;
      }

      if (!hasPermission) {
        // Service disabled (GPS off)
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('GPS is disabled. Please turn on Location.'),
              backgroundColor: AppTheme.errorColor,
              duration: const Duration(seconds: 5),
              action: SnackBarAction(
                label: 'Enable',
                textColor: Colors.white,
                onPressed: Geolocator.openLocationSettings,
              ),
            ),
          );
        }
        setState(() => _isLoadingLocation = false);
        return;
      }

      // 2. Get location (service handles 15 s timeout + last-known fallback)
      final location = await _locationService.getCurrentLocation();

      if (!mounted) return;

      if (location != null) {
        setState(() {
          _geoLocation = location;
          // Show address if available, otherwise show coordinates
          _locationController.text = location.address ??
              'Lat: ${location.latitude.toStringAsFixed(5)}, '
                  'Lon: ${location.longitude.toStringAsFixed(5)}';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location captured successfully!'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Could not get location. Ensure GPS is on and try again.'),
            backgroundColor: AppTheme.errorColor,
            duration: Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Location error: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: AppTheme.errorColor,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingLocation = false);
    }
  }

  Future<void> _submitReport() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedImage == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select an image'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
        return;
      }

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final itemsProvider = Provider.of<ItemsProvider>(context, listen: false);

      final success = await itemsProvider.addItem(
        userId: authProvider.user!.uid,
        userName: authProvider.userModel?.displayName ??
            authProvider.user?.displayName ??
            'MUBS User',
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        status: _selectedStatus,
        category: _selectedCategory,
        location: _locationController.text.trim().isEmpty
            ? null
            : _locationController.text.trim(),
        contactInfo: _contactController.text.trim().isEmpty
            ? null
            : _contactController.text.trim(),
        imageXFile: _selectedImage!,
        geoLocation: _geoLocation,
      );

      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Item reported successfully!'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        _resetForm();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(itemsProvider.errorMessage ?? 'Failed to report item'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _titleController.clear();
    _descriptionController.clear();
    _locationController.clear();
    _contactController.clear();
    setState(() {
      _selectedImage = null;
      _selectedStatus = AppConstants.statusLost;
      _selectedCategory = AppConstants.itemCategories[0];
      _geoLocation = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Image upload
              GestureDetector(
                onTap: _showImageSourceDialog,
                child: Container(
                  height: 200,
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.grey.shade300,
                      style: BorderStyle.solid,
                      width: 2,
                    ),
                  ),
                  child: _selectedImage != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: kIsWeb
                              ? Image.network(
                                  _selectedImage!.path,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                )
                              : Image.file(
                                  File(_selectedImage!.path),
                                  fit: BoxFit.cover,
                                ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.cloud_upload_outlined,
                              size: 48,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Click to upload or drag and drop',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'SVG, PNG, JPG or GIF',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 24),

              // Item name
              CustomTextField(
                controller: _titleController,
                hintText: 'e.g., Black Leather Wallet',
                labelText: 'Item Name',
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter item name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Description
              CustomTextField(
                controller: _descriptionController,
                hintText: 'A short description of the item...',
                labelText: 'Description',
                maxLines: 4,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter description';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Status (Lost/Found)
              const Text(
                'Status',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildStatusButton(
                      AppConstants.statusLost,
                      _selectedStatus == AppConstants.statusLost,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildStatusButton(
                      AppConstants.statusFound,
                      _selectedStatus == AppConstants.statusFound,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Category dropdown
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Category',
                ),
                items: AppConstants.itemCategories.map((category) {
                  return DropdownMenuItem(
                    value: category,
                    child: Text(category),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedCategory = value!;
                  });
                },
              ),
              const SizedBox(height: 16),

              // Location (Optional) with GPS button
              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _locationController,
                      hintText: 'e.g., Library, Block B',
                      labelText: 'Location (Optional)',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 56,
                    width: 56,
                    decoration: BoxDecoration(
                      color: _geoLocation != null 
                          ? AppTheme.successColor 
                          : AppTheme.primaryColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: IconButton(
                      onPressed: _isLoadingLocation ? null : _getCurrentLocation,
                      icon: _isLoadingLocation
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              _geoLocation != null 
                                  ? Icons.check_circle 
                                  : Icons.my_location,
                              color: Colors.white,
                            ),
                      tooltip: 'Capture GPS Location',
                    ),
                  ),
                ],
              ),
              if (_geoLocation != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on, size: 16, color: AppTheme.successColor),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'GPS: ${_geoLocation!.latitude.toStringAsFixed(6)}, ${_geoLocation!.longitude.toStringAsFixed(6)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.successColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // Contact info (Optional)
              CustomTextField(
                controller: _contactController,
                hintText: 'Phone number or email',
                labelText: 'Contact Info (Optional)',
              ),
              const SizedBox(height: 32),

              // Submit button
              Consumer<ItemsProvider>(
                builder: (context, itemsProvider, _) {
                  return SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed:
                          itemsProvider.isLoading ? null : _submitReport,
                      child: itemsProvider.isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Submit Report'),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
  }

  Widget _buildStatusButton(String status, bool isSelected) {
    return OutlinedButton(
      onPressed: () {
        setState(() {
          _selectedStatus = status;
        });
      },
      style: OutlinedButton.styleFrom(
        backgroundColor: isSelected ? AppTheme.primaryColor : Colors.white,
        foregroundColor: isSelected ? Colors.white : AppTheme.primaryColor,
        side: BorderSide(
          color: isSelected ? AppTheme.primaryColor : Colors.grey.shade300,
        ),
      ),
      child: Text(status),
    );
  }
}