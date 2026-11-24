import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../core/constants/menu_items.dart';
import '../../core/services/cache_service.dart';
import '../../data/models/user_response.dart';
import '../bloc/user/user_bloc.dart';
import '../bloc/user/user_event.dart';
import '../bloc/user/user_state.dart';
import '../bloc/auth/auth_bloc.dart';
import '../bloc/auth/auth_event.dart';

class AppDrawer extends StatefulWidget {
  const AppDrawer({super.key});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  String _version = '';
  String _buildNumber = '';
  late CacheService _cacheService;
  bool _isRefreshingInBackground = false;

  @override
  void initState() {
    super.initState();
    _cacheService = context.read<CacheService>();
    
    // Load user data - with cache first strategy
    _loadUserDataWithCache();
    _loadPackageInfo();
  }

  Future<void> _loadUserDataWithCache() async {
    // Check cache first
    final cachedUser = await _cacheService.get('user_profile');
    
    if (cachedUser != null) {
      debugPrint('✅ Using cached user profile (instant load)');
      // Don't load from API if we have cache
      return;
    }
    
    // No cache - fetch from API
    debugPrint('📡 No cache found, fetching from API...');
    context.read<UserBloc>().add(LoadUser());
  }

  Future<void> _loadPackageInfo() async {
    final packageInfo = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(() {
        _version = packageInfo.version;
        _buildNumber = packageInfo.buildNumber;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: Column(
        children: [
          _buildDrawerHeader(),
          Expanded(
            child: BlocBuilder<UserBloc, UserState>(
              builder: (context, state) {
                List<MenuItem> filteredMenus = [];
                
                if (state is UserLoaded) {
                  final userRole = state.userData.role.name;
                  
                  // Cache user profile with role
                  _cacheService.set(
                    'user_profile',
                    {
                      'name': state.userData.user.name,
                      'email': state.userData.user.email,
                      'role': userRole,
                    },
                    maxAge: const Duration(hours: 24),
                  );
                  
                  filteredMenus = getFilteredMenuItems(userRole);
                } else if (state is UserLoading) {
                  // Show cached menus while loading
                  return FutureBuilder(
                    future: _cacheService.get('user_profile'),
                    builder: (context, snapshot) {
                      if (snapshot.hasData && snapshot.data != null) {
                        try {
                          final cachedMap = snapshot.data;
                          if (cachedMap is Map) {
                            final cachedData = Map<String, dynamic>.from(cachedMap as Map);
                            final cachedRole = cachedData['role'] as String? ?? '';
                            final cachedMenus = getFilteredMenuItems(cachedRole);
                            
                            return ListView(
                              padding: EdgeInsets.zero,
                              children: cachedMenus.map((item) => _buildMenuItem(item)).toList(),
                            );
                          }
                        } catch (e) {
                          debugPrint('⚠️ Error casting cache: $e');
                        }
                      }
                      return _buildShimmerLoading();
                    },
                  );
                } else if (state is UserError) {
                  // Show cached menus on error
                  return FutureBuilder(
                    future: _cacheService.get('user_profile'),
                    builder: (context, snapshot) {
                      if (snapshot.hasData && snapshot.data != null) {
                        try {
                          final cachedMap = snapshot.data;
                          if (cachedMap is Map) {
                            final cachedData = Map<String, dynamic>.from(cachedMap as Map);
                            final cachedRole = cachedData['role'] as String? ?? '';
                            final cachedMenus = getFilteredMenuItems(cachedRole);
                            
                            if (cachedMenus.isNotEmpty) {
                              return ListView(
                                padding: EdgeInsets.zero,
                                children: cachedMenus.map((item) => _buildMenuItem(item)).toList(),
                              );
                            }
                          }
                        } catch (e) {
                          debugPrint('⚠️ Error casting cache: $e');
                        }
                      }
                      
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.error_outline, size: 48, color: Colors.red),
                              const SizedBox(height: 16),
                              const Text('Gagal memuat menu'),
                              const SizedBox(height: 8),
                              ElevatedButton(
                                onPressed: () => context.read<UserBloc>().add(LoadUser()),
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                } else {
                  // Try show cached menus
                  return FutureBuilder(
                    future: _cacheService.get('user_profile'),
                    builder: (context, snapshot) {
                      if (snapshot.hasData && snapshot.data != null) {
                        try {
                          final cachedMap = snapshot.data;
                          if (cachedMap is Map) {
                            final cachedData = Map<String, dynamic>.from(cachedMap as Map);
                            final cachedRole = cachedData['role'] as String? ?? '';
                            final cachedMenus = getFilteredMenuItems(cachedRole);
                            
                            return ListView(
                              padding: EdgeInsets.zero,
                              children: cachedMenus.map((item) => _buildMenuItem(item)).toList(),
                            );
                          }
                        } catch (e) {
                          debugPrint('⚠️ Error casting cache: $e');
                        }
                      }
                      return _buildShimmerLoading();
                    },
                  );
                }

                if (filteredMenus.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20.0),
                      child: Text(
                        'Tidak ada menu yang tersedia untuk role Anda',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                return ListView(
                  padding: EdgeInsets.zero,
                  children: filteredMenus.map((item) => _buildMenuItem(item)).toList(),
                );
              },
            ),
          ),
          const Divider(height: 1),
          _buildLogoutWithVersion(),
        ],
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: 8,
      itemBuilder: (context, index) {
        return Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Container(
                    height: 16,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLogoutWithVersion() {
    final currentYear = DateTime.now().year;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text(
                'Logout',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
              ),
              onTap: () => _showLogoutDialog(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_version.isNotEmpty)
                  Text(
                    'v$_version${_buildNumber.isNotEmpty ? '+$_buildNumber' : ''}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                Text(
                  '© $currentYear',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Apakah Anda yakin ingin logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _performLogout();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  void _performLogout() async {
    context.read<AuthBloc>().add(LogoutRequested());
    await Future.delayed(const Duration(milliseconds: 100));
    
    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        '/',
        (route) => false,
      );
    }
  }

  Widget _buildDrawerHeader() {
    return BlocBuilder<UserBloc, UserState>(
      builder: (context, state) {
        if (state is UserLoaded) {
          final userData = state.userData;
          
          // Cache user profile untuk next open (24 jam)
          _cacheService.set(
            'user_profile',
            {
              'name': userData.name,
              'email': userData.email,
              'role': userData.roleName,
            },
            maxAge: const Duration(hours: 24),
          );
          
          return _buildUserHeader(userData, context);
        } else if (state is UserLoading) {
          // Try show cached data while loading
          return FutureBuilder(
            future: _cacheService.get('user_profile'),
            builder: (context, snapshot) {
              if (snapshot.hasData && snapshot.data != null) {
                try {
                  final cachedMap = snapshot.data;
                  if (cachedMap is Map) {
                    final cachedData = Map<String, dynamic>.from(cachedMap as Map);
                    return _buildCachedUserHeader(cachedData, context);
                  }
                } catch (e) {
                  debugPrint('⚠️ Error casting cache: $e');
                }
              }
              return _buildDrawerHeaderShimmer();
            },
          );
        } else if (state is UserError) {
          // Show cached data on error
          return FutureBuilder(
            future: _cacheService.get('user_profile'),
            builder: (context, snapshot) {
              if (snapshot.hasData && snapshot.data != null) {
                try {
                  final cachedMap = snapshot.data;
                  if (cachedMap is Map) {
                    final cachedData = Map<String, dynamic>.from(cachedMap as Map);
                    return _buildCachedUserHeader(cachedData, context);
                  }
                } catch (e) {
                  debugPrint('⚠️ Error casting cache: $e');
                }
              }
              return _buildDrawerHeaderError();
            },
          );
        } else {
          // Try show cached data
          return FutureBuilder(
            future: _cacheService.get('user_profile'),
            builder: (context, snapshot) {
              if (snapshot.hasData && snapshot.data != null) {
                try {
                  final cachedMap = snapshot.data;
                  if (cachedMap is Map) {
                    final cachedData = Map<String, dynamic>.from(cachedMap as Map);
                    return _buildCachedUserHeader(cachedData, context);
                  }
                } catch (e) {
                  debugPrint('⚠️ Error casting cache: $e');
                }
              }
              return _buildDrawerHeaderShimmer();
            },
          );
        }
      },
    );
  }

  Widget _buildUserHeader(UserData user, BuildContext context) {
    return UserAccountsDrawerHeader(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: const AssetImage('assets/images/logo.jpg'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: 0.6),
            BlendMode.darken,
          ),
        ),
      ),
      currentAccountPicture: CircleAvatar(
        backgroundColor: Colors.white,
        child: Text(
          user.name[0].toUpperCase(),
          style: TextStyle(
            fontSize: 32,
            color: Theme.of(context).primaryColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      accountName: Text(
        user.name,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 16,
          color: Colors.white,
        ),
      ),
      accountEmail: Text(
        user.email,
        style: const TextStyle(color: Colors.white),
      ),
    );
  }

  Widget _buildCachedUserHeader(Map<String, dynamic> cachedData, BuildContext context) {
    final name = cachedData['name'] as String? ?? 'User';
    final email = cachedData['email'] as String? ?? '';
    
    // Safely handle first character
    final firstChar = name.isNotEmpty ? name[0].toUpperCase() : 'U';
    
    return UserAccountsDrawerHeader(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: const AssetImage('assets/images/logo.jpg'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: 0.6),
            BlendMode.darken,
          ),
        ),
      ),
      currentAccountPicture: CircleAvatar(
        backgroundColor: Colors.white,
        child: Text(
          firstChar,
          style: TextStyle(
            fontSize: 32,
            color: Theme.of(context).primaryColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      accountName: Text(
        name,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 16,
          color: Colors.white,
        ),
      ),
      accountEmail: Text(
        email,
        style: const TextStyle(color: Colors.white),
      ),
    );
  }

  Widget _buildDrawerHeaderShimmer() {
    return DrawerHeader(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: const AssetImage('assets/images/logo.jpg'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: 0.6),
            BlendMode.darken,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white,
                ),
                const SizedBox(height: 12),
                Container(
                  width: 150,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 200,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerHeaderError() {
    return DrawerHeader(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: const AssetImage('assets/images/logo.jpg'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: 0.6),
            BlendMode.darken,
          ),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.white),
          const SizedBox(height: 8),
          const Text(
            'Failed to load user',
            style: TextStyle(color: Colors.white, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.read<UserBloc>().add(LoadUser()),
            child: const Text('Retry', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem(MenuItem item) {
    return ListTile(
      leading: Icon(item.icon),
      title: Text(item.label),
      onTap: () {
        Navigator.pop(context);
        if (item.path != null) {
          if (item.path == '/dashboard') {
            Navigator.pushReplacementNamed(context, item.path!);
          } else {
            Navigator.pushNamed(context, item.path!);
          }
        }
      },
    );
  }
}
