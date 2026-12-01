import 'package:flutter/material.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../bloc/tax/tax_bloc.dart';
import '../../../bloc/tax/tax_state.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/providers/language_provider.dart';
import '../../../../data/models/promotion/promo_validation_response.dart';
import '../../../../data/models/voucher/voucher_model.dart';
import '../../../../data/models/voucher/voucher_validation_response.dart';
import '../../../../data/models/tables/qr_code_model.dart';
import 'order_list_section.dart';

class PaymentSectionLocalized extends StatelessWidget {
  final TextEditingController customerNameController;
  final TextEditingController customerPhoneController;
  final TextEditingController tableSearchController;
  final TextEditingController notesController;
  final TextEditingController promoCodeController;
  final TextEditingController referralCodeController;
  final String orderMethod;
  final String? selectedTableNumber;
  final PromoValidation? appliedPromo;
  final List<QrCodeModel> filteredTables;
  final bool isLoadingTables;
  final FocusNode tableFocusNode;
  final LayerLink layerLink;
  final Map<String, CartItem> cart;
  final List<Map<String, dynamic>> activeTaxes;
  final bool isCreatingOrder;
  final List<VoucherModel> vouchers;
  final bool isLoadingVouchers;
  final String? selectedVoucherCode;
  final Function(String) onOrderMethodChanged;
  final Function() onValidatePromoCode;
  final Function() onRemovePromo;
  final Function(String) onTableSearchChanged;
  final Function() onCreateOrder;
  final Function(String?) onVoucherChanged;

  const PaymentSectionLocalized({
    super.key,
    required this.customerNameController,
    required this.customerPhoneController,
    required this.tableSearchController,
    required this.notesController,
    required this.promoCodeController,
    required this.referralCodeController,
    required this.orderMethod,
    required this.selectedTableNumber,
    required this.appliedPromo,
    required this.filteredTables,
    required this.isLoadingTables,
    required this.tableFocusNode,
    required this.layerLink,
    required this.cart,
    required this.activeTaxes,
    required this.isCreatingOrder,
    required this.vouchers,
    required this.isLoadingVouchers,
    required this.selectedVoucherCode,
    required this.onOrderMethodChanged,
    required this.onValidatePromoCode,
    required this.onRemovePromo,
    required this.onTableSearchChanged,
    required this.onCreateOrder,
    required this.onVoucherChanged,
  });

  double get _subtotal {
    if (appliedPromo != null && appliedPromo!.bundle != null) {
      return _calculateBundleSubtotal();
    }
    return cart.values.fold(
      0,
      (sum, item) => sum + (item.product.basePrice * item.quantity),
    );
  }

  double _calculateBundleSubtotal() {
    final bundle = appliedPromo!.bundle!;
    final bundleProductId = bundle['product_id'] as String;
    final bundlePrice = (bundle['bundle_price'] as num).toDouble();
    final requiredQty = bundle['required_qty'] as int;

    double total = 0;
    bool hasBundleProduct = false;

    for (var item in cart.values) {
      if (item.product.id == bundleProductId) {
        hasBundleProduct = true;
        if (item.quantity >= requiredQty) {
          final bundleCount = (item.quantity / requiredQty).floor();
          final remainingQty = item.quantity % requiredQty;
          total += bundleCount * bundlePrice;
          total += remainingQty * item.product.basePrice;
        } else {
          total += item.product.basePrice * item.quantity;
        }
      } else {
        total += item.product.basePrice * item.quantity;
      }
    }

    if (!hasBundleProduct && bundle['auto_add'] == true) {
      total += bundlePrice;
    }

    return total;
  }

  int get _discountAmount {
    if (appliedPromo == null) return 0;
    if (appliedPromo!.bundle != null) return 0;
    return appliedPromo!.calculateDiscount(_subtotal);
  }

  double get _subtotalAfterDiscount => _subtotal - _discountAmount;

  double _calculateTaxAmount(List<Map<String, dynamic>> taxes) {
    if (taxes.isEmpty) return 0;

    double totalTaxAmount = 0;
    double scAmount = 0;
    double pb1Amount = 0;

    final sortedTaxes = List<Map<String, dynamic>>.from(taxes);
    sortedTaxes.sort((a, b) {
      final aName = (a['name'] as String? ?? '').toUpperCase();
      final bName = (b['name'] as String? ?? '').toUpperCase();
      if (aName.contains('SERVICE') && !bName.contains('SERVICE')) return -1;
      if (!aName.contains('SERVICE') && bName.contains('SERVICE')) return 1;
      return aName.compareTo(bName);
    });

    for (var tax in sortedTaxes) {
      final taxName = (tax['name'] as String? ?? '').toUpperCase();
      final taxRate = (tax['rate'] as num? ?? tax['percentage'] as num? ?? 0)
          .toDouble();

      if (orderMethod == 'TAKE_AWAY' && taxName.contains('SERVICE')) continue;

      if (taxName.contains('SERVICE')) {
        scAmount = _subtotalAfterDiscount * (taxRate / 100);
        totalTaxAmount += scAmount;
      } else if (taxName.contains('PB1') || taxName.contains('PB 1')) {
        final includeScInBase =
            tax['include_sc_in_base'] == true || tax['include_sc_in_base'] == 1;
        final pb1Base = includeScInBase
            ? (_subtotalAfterDiscount + scAmount)
            : _subtotalAfterDiscount;
        pb1Amount = pb1Base * (taxRate / 100);
        totalTaxAmount += pb1Amount;
      } else {
        final otherTaxAmount = _subtotalAfterDiscount * (taxRate / 100);
        totalTaxAmount += otherTaxAmount;
      }
    }

    return totalTaxAmount;
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    );

    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;

        return Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: Colors.grey[300]!)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  AppLocalizations.get('payment_method', locale),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Table Selection with Localization
                      Autocomplete<QrCodeModel>(
                        key: ValueKey(selectedTableNumber ?? ''),
                        initialValue: selectedTableNumber != null
                            ? TextEditingValue(text: selectedTableNumber!)
                            : null,
                        optionsBuilder: (TextEditingValue textEditingValue) {
                          if (textEditingValue.text.isEmpty) {
                            return filteredTables;
                          }
                          return filteredTables.where((table) {
                            return table.tableNumber.toLowerCase().contains(
                              textEditingValue.text.toLowerCase(),
                            );
                          });
                        },
                        displayStringForOption: (QrCodeModel table) =>
                            table.tableNumber,
                        fieldViewBuilder:
                            (
                              context,
                              textEditingController,
                              focusNode,
                              onFieldSubmitted,
                            ) {
                              return TextField(
                                controller: textEditingController,
                                focusNode: focusNode,
                                decoration: InputDecoration(
                                  labelText: AppLocalizations.get(
                                    'table_number',
                                    locale,
                                  ),
                                  hintText: AppLocalizations.get(
                                    'search_products',
                                    locale,
                                  ),
                                  filled: true,
                                  fillColor: Colors.blue[50],
                                  border: const OutlineInputBorder(),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  suffixIcon: isLoadingTables
                                      ? const Padding(
                                          padding: EdgeInsets.all(12.0),
                                          child: SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        )
                                      : const Icon(Icons.arrow_drop_down),
                                ),
                              );
                            },
                        optionsViewBuilder: (context, onSelected, options) {
                          return Align(
                            alignment: Alignment.topLeft,
                            child: Material(
                              elevation: 4.0,
                              borderRadius: BorderRadius.circular(8),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxHeight: 200,
                                  maxWidth: 300,
                                ),
                                child: Container(
                                  color: Colors.blue[50],
                                  child: ListView.builder(
                                    padding: EdgeInsets.zero,
                                    shrinkWrap: true,
                                    itemCount: options.length,
                                    itemBuilder: (context, index) {
                                      final table = options.elementAt(index);
                                      return InkWell(
                                        onTap: () {
                                          onSelected(table);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 12,
                                          ),
                                          decoration: BoxDecoration(
                                            border: Border(
                                              bottom: BorderSide(
                                                color:
                                                    index < options.length - 1
                                                    ? Colors.grey.shade200
                                                    : Colors.transparent,
                                                width: 1,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            table.tableNumber,
                                            style: const TextStyle(
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                        onSelected: (QrCodeModel table) {
                          onTableSearchChanged(table.tableNumber);
                        },
                      ),
                      const SizedBox(height: 12),

                      // Customer Name - Localized
                      TextField(
                        controller: customerNameController,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.get(
                            'customer_name',
                            locale,
                          ),
                          hintText: AppLocalizations.get('optional', locale),
                          border: const OutlineInputBorder(),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Customer Phone - Localized
                      TextField(
                        controller: customerPhoneController,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.get(
                            'customer_phone',
                            locale,
                          ),
                          hintText: AppLocalizations.get('optional', locale),
                          border: const OutlineInputBorder(),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 12),

                      // Voucher Dropdown - Localized
                      DropdownButtonFormField<String>(
                        value: selectedVoucherCode,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.get(
                            'payment_methods',
                            locale,
                          ),
                          border: const OutlineInputBorder(),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        hint: Text(
                          isLoadingVouchers
                              ? AppLocalizations.get('loading', locale)
                              : (vouchers.isEmpty
                                    ? AppLocalizations.get('no_results', locale)
                                    : AppLocalizations.get('select', locale)),
                        ),
                        isExpanded: true,
                        items: vouchers.isEmpty
                            ? null
                            : vouchers.map((voucher) {
                                String displayText =
                                    '${voucher.code} - ${voucher.name}';
                                if (voucher.type == 'discount' &&
                                    voucher.discountValue != null) {
                                  if (voucher.discountType == 'percentage') {
                                    displayText +=
                                        ' (${voucher.discountValue!.toInt()}%)';
                                  } else {
                                    displayText +=
                                        ' (Rp ${NumberFormat('#,###', 'id_ID').format(voucher.discountValue)})';
                                  }
                                }
                                return DropdownMenuItem<String>(
                                  value: voucher.code,
                                  child: Text(
                                    displayText,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                );
                              }).toList(),
                        onChanged: (isLoadingVouchers || vouchers.isEmpty)
                            ? null
                            : (value) {
                                onVoucherChanged(value);
                                if (value != null && value.isNotEmpty) {
                                  promoCodeController.text = value;
                                  // Validate the selected voucher
                                  Future.microtask(() => onValidatePromoCode());
                                } else {
                                  promoCodeController.text = '';
                                  onRemovePromo();
                                }
                              },
                      ),
                      const SizedBox(height: 12),

                      // Applied Promo Display
                      if (appliedPromo != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.green),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle,
                                  color: Colors.green,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        appliedPromo!.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        appliedPromo!.description,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: onRemovePromo,
                                  style: IconButton.styleFrom(
                                    backgroundColor: Colors.red.withValues(
                                      alpha: 0.1,
                                    ),
                                    foregroundColor: Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),

                      // Order Method - Localized
                      Text(
                        AppLocalizations.get('order_method', locale),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => onOrderMethodChanged('DINE_IN'),
                              icon: const Icon(Icons.restaurant),
                              label: Text(
                                AppLocalizations.get('dine_in', locale),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: orderMethod == 'DINE_IN'
                                    ? Colors.blue
                                    : Colors.grey[300],
                                foregroundColor: orderMethod == 'DINE_IN'
                                    ? Colors.white
                                    : Colors.black,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  onOrderMethodChanged('TAKE_AWAY'),
                              icon: const Icon(Icons.shopping_bag),
                              label: Text(
                                AppLocalizations.get('take_away', locale),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: orderMethod == 'TAKE_AWAY'
                                    ? Colors.blue
                                    : Colors.grey[300],
                                foregroundColor: orderMethod == 'TAKE_AWAY'
                                    ? Colors.white
                                    : Colors.black,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Tax Summary
                      BlocBuilder<TaxBloc, TaxState>(
                        buildWhen: (previous, current) {
                          if (previous.runtimeType != current.runtimeType)
                            return true;
                          if (current is TaxLoaded && previous is TaxLoaded) {
                            return current.taxRules.length !=
                                previous.taxRules.length;
                          }
                          return false;
                        },
                        builder: (context, taxState) {
                          List<Map<String, dynamic>> currentTaxes = [];

                          if (taxState is TaxLoaded &&
                              taxState.taxRules.isNotEmpty) {
                            currentTaxes = taxState.taxRules
                                .map(
                                  (tax) => {
                                    'name': tax.name,
                                    'percentage': tax.rate,
                                    'code': tax.code,
                                  },
                                )
                                .toList();
                          }

                          final displayTaxes = currentTaxes.isNotEmpty
                              ? currentTaxes
                              : activeTaxes;
                          final applicableTaxes = orderMethod == 'TAKE_AWAY'
                              ? displayTaxes.where((tax) {
                                  final taxName = (tax['name'] as String? ?? '')
                                      .toUpperCase();
                                  return !taxName.contains('SERVICE');
                                }).toList()
                              : displayTaxes;

                          final taxAmount = _calculateTaxAmount(
                            applicableTaxes,
                          );
                          final total = _subtotalAfterDiscount + taxAmount;

                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              children: [
                                // Bundle Display
                                if (appliedPromo != null &&
                                    appliedPromo!.isBundle) ...[
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    margin: const EdgeInsets.only(bottom: 12),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.blue),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.card_giftcard,
                                              color: Colors.blue,
                                              size: 16,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Bundle: ${appliedPromo!.name}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.blue,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Bundle ${appliedPromo!.bundleRequiredQty} item = ${currencyFormat.format(appliedPromo!.bundlePrice)}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],

                                // Subtotal - Localized
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      AppLocalizations.get('subtotal', locale),
                                    ),
                                    Text(currencyFormat.format(_subtotal)),
                                  ],
                                ),

                                // Discount - Localized
                                if (_discountAmount > 0) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${AppLocalizations.get('discount', locale)} (${appliedPromo!.name})',
                                      ),
                                      Text(
                                        '- ${currencyFormat.format(_discountAmount)}',
                                        style: const TextStyle(
                                          color: Colors.red,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],

                                // Tax Breakdown - Localized
                                ...() {
                                  final sortedTaxes =
                                      List<Map<String, dynamic>>.from(
                                        applicableTaxes,
                                      );
                                  sortedTaxes.sort((a, b) {
                                    final aName = (a['name'] as String? ?? '')
                                        .toUpperCase();
                                    final bName = (b['name'] as String? ?? '')
                                        .toUpperCase();
                                    if (aName.contains('SERVICE') &&
                                        !bName.contains('SERVICE'))
                                      return -1;
                                    if (!aName.contains('SERVICE') &&
                                        bName.contains('SERVICE'))
                                      return 1;
                                    return aName.compareTo(bName);
                                  });

                                  return sortedTaxes.map((tax) {
                                    double runningTotal =
                                        _subtotalAfterDiscount;
                                    for (var t in sortedTaxes) {
                                      if (t == tax) break;
                                      runningTotal +=
                                          runningTotal *
                                          (t['percentage'] / 100);
                                    }
                                    final taxAmt =
                                        runningTotal *
                                        (tax['percentage'] / 100);

                                    return Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            '${tax['name']} (${tax['percentage'].toInt()}%)',
                                          ),
                                          Text(currencyFormat.format(taxAmt)),
                                        ],
                                      ),
                                    );
                                  });
                                }(),

                                const Divider(),

                                // Total - Localized
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      AppLocalizations.get('total', locale),
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      currencyFormat.format(total),
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
