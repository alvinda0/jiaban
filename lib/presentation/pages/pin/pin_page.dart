import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class PinPage extends StatefulWidget {
  const PinPage({Key? key}) : super(key: key);

  @override
  State<PinPage> createState() => _PinPageState();
}

class _PinPageState extends State<PinPage> {
  late TextEditingController _pinController;
  late TextEditingController _currentPinController;
  bool _isLoading = false;
  bool _showPin = false;
  String? _currentPin;

  @override
  void initState() {
    super.initState();
    _pinController = TextEditingController();
    _currentPinController = TextEditingController();
  }

  @override
  void dispose() {
    _pinController.dispose();
    _currentPinController.dispose();
    super.dispose();
  }

  Future<void> _setPIN() async {
    if (_pinController.text.isEmpty) {
      _showErrorSnackBar('PIN harus diisi');
      return;
    }

    if (_pinController.text.length != 6) {
      _showErrorSnackBar('PIN harus 6 digit');
      return;
    }

    if (!RegExp(r'^\d+$').hasMatch(_pinController.text)) {
      _showErrorSnackBar('PIN hanya boleh berisi angka');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final dioClient = context.read<DioClient>();
      
      // Get current user info from shared preferences or auth provider
      // For now, using 'me' endpoint to get current user ID
      final meResponse = await dioClient.dio.get('/auth/me');
      final userId = meResponse.data['data']['id'];
      
      final response = await dioClient.dio.put(
        '/users/$userId/pin',
        data: {'pin': _pinController.text},
      );

      if (response.statusCode == 200) {
        _showSuccessSnackBar('PIN berhasil diatur');
        setState(() {
          _currentPin = _pinController.text;
          _pinController.clear();
        });
      }
    } on DioException catch (e) {
      _showErrorSnackBar(
        e.response?.data['message'] ?? 'Gagal mengatur PIN',
      );
    } catch (e) {
      _showErrorSnackBar('Terjadi kesalahan: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola PIN'),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Info Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Colors.blue.shade700,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'PIN digunakan untuk pembatalan pesanan',
                          style: TextStyle(
                            color: Colors.blue.shade700,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '• Hanya untuk role Captain dan Superuser\n'
                    '• PIN terdiri dari 6 digit angka\n'
                    '• Digunakan untuk membatalkan pesanan atau item\n'
                    '• Gagal 3x akan terkunci 15 menit',
                    style: TextStyle(
                      color: Colors.blue.shade700,
                      fontSize: 13,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Set PIN Section
            Text(
              'Atur PIN Baru',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            // PIN Input
            TextField(
              controller: _pinController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              obscureText: !_showPin,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, letterSpacing: 8),
              decoration: InputDecoration(
                hintText: '••••••',
                hintStyle: const TextStyle(fontSize: 24, letterSpacing: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                counterText: '',
                suffixIcon: IconButton(
                  icon: Icon(
                    _showPin ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() => _showPin = !_showPin);
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Masukkan 6 digit angka untuk PIN Anda',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
            ),
            const SizedBox(height: 24),

            // Set Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _setPIN,
                icon: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(_isLoading ? 'Menyimpan...' : 'Simpan PIN'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey,
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Current PIN Status
            if (_currentPin != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: Colors.green.shade700,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'PIN sudah diatur dan siap digunakan',
                        style: TextStyle(
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],

            // Usage Section
            Text(
              'Cara Penggunaan PIN',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _buildUsageStep(
              '1',
              'Buka Pesanan',
              'Pilih pesanan yang ingin dibatalkan dari daftar pesanan',
            ),
            const SizedBox(height: 16),
            _buildUsageStep(
              '2',
              'Pilih Aksi',
              'Pilih apakah akan membatalkan:\n'
              '• Seluruh pesanan\n'
              '• Item tertentu\n'
              '• Mengurangi jumlah item',
            ),
            const SizedBox(height: 16),
            _buildUsageStep(
              '3',
              'Masukkan PIN',
              'Masukkan PIN 6 digit yang sudah Anda atur',
            ),
            const SizedBox(height: 16),
            _buildUsageStep(
              '4',
              'Tambah Alasan',
              'Tuliskan alasan pembatalan (opsional)',
            ),
            const SizedBox(height: 16),
            _buildUsageStep(
              '5',
              'Konfirmasi',
              'Tekan tombol konfirmasi untuk menyelesaikan pembatalan',
            ),
            const SizedBox(height: 32),

            // Security Tips
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.security,
                        color: Colors.orange.shade700,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Tips Keamanan',
                        style: TextStyle(
                          color: Colors.orange.shade700,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '• Jangan bagikan PIN kepada siapa pun\n'
                    '• Ganti PIN secara berkala\n'
                    '• Hindari PIN yang mudah ditebak\n'
                    '• Jika lupa, hubungi Superuser',
                    style: TextStyle(
                      color: Colors.orange.shade700,
                      fontSize: 13,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUsageStep(String number, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.blue,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.grey,
                      height: 1.5,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
