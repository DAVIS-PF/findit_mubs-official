class AppConstants {
  static const String appName = 'FindIT MUBS';
  
  // Collections
  static const String usersCollection = 'users';
  static const String itemsCollection = 'items';
  static const String chatsCollection = 'chats';
  static const String messagesCollection = 'messages';
  static const String notificationsCollection = 'notifications';
  static const String matchesCollection = 'matches';
  static const String claimsCollection = 'claims';
  static const String reputationCollection = 'reputation';
  
  // Storage
  static const String itemImagesFolder = 'item_images';
  static const String profileImagesFolder = 'profile_images';
  
  // Categories
  static const List<String> itemCategories = [
    'Electronics',
    'Documents',
    'Keys',
    'Books',
    'Bags',
    'Accessories',
    'Clothing',
    'Other',
  ];
  
  // Status
  static const String statusLost = 'Lost';
  static const String statusFound = 'Found';
  
  // Locations
  static const List<String> commonLocations = [
    'Library',
    'Cafeteria',
    'Lecture Hall',
    'Parking Lot',
    'Block A',
    'Block B',
    'Block C',
    'Sports Ground',
    'Administration Block',
    'Other',
  ];
}