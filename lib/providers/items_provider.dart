import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/item_model.dart';
import '../models/location_model.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../services/notification_service.dart';
import '../services/matching_service.dart';
import '../services/database_service.dart';

class ItemsProvider with ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final NotificationService _notificationService = NotificationService();
  final MatchingService _matchingService = MatchingService();
  final DatabaseService _dbService = DatabaseService();

  List<ItemModel> _items = [];
  List<ItemModel> _filteredItems = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _selectedFilter = 'All';
  String _searchQuery = '';

  List<ItemModel> get items => _filteredItems;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get selectedFilter => _selectedFilter;

  // Initialize and listen to items
  Future<void> initializeItems() async {
    // Load from SQLite cache first for immediate display
    try {
      final cachedItems = await _dbService.getAllItems();
      if (cachedItems.isNotEmpty) {
        _items = cachedItems;
        _applyFilters();
        notifyListeners();
      }
    } catch (e) {
      // ignore cache read errors
    }

    // Sync from Firestore and keep SQLite cache updated
    _firestoreService.getItems().listen(
      (items) {
        _items = items;
        _applyFilters();
        notifyListeners();
        _dbService.insertOrUpdateItems(items).catchError((_) {});
      },
      onError: (_) {},
    );
  }

  // Add new item
  Future<bool> addItem({
    required String userId,
    required String userName,
    required String title,
    required String description,
    required String status,
    required String category,
    String? location,
    String? contactInfo,
    required XFile imageXFile,
    LocationModel? geoLocation,
  }) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      // Upload image
      final imageUrl = await _storageService.uploadItemImage(imageXFile);

      // Generate keywords for matching
      final keywords = _generateKeywords(title, description, category);

      // Create item
      final item = ItemModel(
        id: '',
        userId: userId,
        userName: userName,
        title: title,
        description: description,
        status: status,
        category: category,
        location: location,
        contactInfo: contactInfo,
        imageUrl: imageUrl,
        createdAt: DateTime.now(),
        keywords: keywords,
        geoLocation: geoLocation,
      );

      // Add to Firestore
      final itemId = await _firestoreService.addItem(item);

      // Build the saved item with its real Firestore ID for matching
      final savedItem = item.copyWith();
      final itemWithId = ItemModel(
        id: itemId,
        userId: savedItem.userId,
        userName: savedItem.userName,
        title: savedItem.title,
        description: savedItem.description,
        status: savedItem.status,
        category: savedItem.category,
        location: savedItem.location,
        contactInfo: savedItem.contactInfo,
        imageUrl: savedItem.imageUrl,
        createdAt: savedItem.createdAt,
        keywords: savedItem.keywords,
        geoLocation: savedItem.geoLocation,
      );

      // Find matches and write MatchModel records to Firestore
      final matches = await _matchingService.findMatches(itemWithId);

      // Notify both users for each match found
      for (final match in matches) {
        final otherUserId = status == 'Lost'
            ? match.foundItemUserId
            : match.lostItemUserId;
        await _notificationService.notifyMatch(match, otherUserId, title);
        await _notificationService.notifyMatch(match, userId, title);
        if (match.id.isNotEmpty) {
          await _matchingService.markNotificationSent(match.id);
        }
      }

      // Also run the lightweight keyword-based notification scan
      await _notificationService.checkForMatches(itemId, status, keywords);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Failed to add item: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Search items
  void searchItems(String query) {
    _searchQuery = query.toLowerCase();
    _applyFilters();
    notifyListeners();
  }

  // Filter items by status
  void filterByStatus(String filter) {
    _selectedFilter = filter;
    _applyFilters();
    notifyListeners();
  }

  // Apply filters and search
  void _applyFilters() {
    _filteredItems = _items.where((item) {
      // Apply status filter
      bool matchesFilter = _selectedFilter == 'All' ||
          item.status == _selectedFilter;

      // Apply search query
      bool matchesSearch = _searchQuery.isEmpty ||
          item.title.toLowerCase().contains(_searchQuery) ||
          item.description.toLowerCase().contains(_searchQuery) ||
          item.category.toLowerCase().contains(_searchQuery);

      return matchesFilter && matchesSearch;
    }).toList();
  }

  // Get user items
  Stream<List<ItemModel>> getUserItems(String userId) {
    return _firestoreService.getUserItems(userId);
  }

  // Delete item
  Future<bool> deleteItem(String itemId, String imageUrl) async {
    try {
      _isLoading = true;
      notifyListeners();

      await _storageService.deleteImage(imageUrl);
      await _firestoreService.deleteItem(itemId);
      await _dbService.deleteItem(itemId);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Failed to delete item';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Mark item as resolved and notify the reporter
  Future<bool> markAsResolved(ItemModel item, String resolvedByName) async {
    try {
      await _firestoreService.updateItem(item.id, {
        'isResolved': true,
        'recoveryStatus': 'recovered',
        'updatedAt': DateTime.now(),
      });
      await _notificationService.notifyItemResolved(
        item.userId,
        item.title,
        resolvedByName,
      );
      return true;
    } catch (e) {
      _errorMessage = 'Failed to update item';
      notifyListeners();
      return false;
    }
  }


  // Generate keywords for matching
  List<String> _generateKeywords(String title, String description, String category) {
    final keywords = <String>{};
    
    // Add words from title
    keywords.addAll(title.toLowerCase().split(' '));
    
    // Add words from description
    keywords.addAll(description.toLowerCase().split(' '));
    
    // Add category
    keywords.add(category.toLowerCase());
    
    // Remove common words and short words
    keywords.removeWhere((word) => 
        word.length < 3 || 
        ['the', 'and', 'for', 'with', 'from'].contains(word)
    );
    
    return keywords.toList();
  }

  // Clear error
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}