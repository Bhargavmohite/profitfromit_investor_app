import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:profit_from_it_investors/model/dashboard_response.dart';
import 'package:profit_from_it_investors/provider/client_switch/client_switch_provider.dart';
import 'package:profit_from_it_investors/utility/app_color.dart';
import 'package:provider/provider.dart';

class ClientSelectionBottomSheet extends StatefulWidget {
  const ClientSelectionBottomSheet({super.key});

  @override
  State<ClientSelectionBottomSheet> createState() =>
      _ClientSelectionBottomSheetState();
}

class _ClientSelectionBottomSheetState
    extends State<ClientSelectionBottomSheet> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  List<ClientList> _filteredClients(List<ClientList> clients, int? masterId) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return clients;

    return clients.where((client) {
      final name = (client.name ?? '').trim().toLowerCase();
      final code = (client.ccode ?? '').trim().toLowerCase();
      return name.contains(query) ||
          code.contains(query) ||
          (masterId != null &&
              client.id == masterId &&
              'my account'.contains(query));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenHeight = mediaQuery.size.height;
    final keyboardInset = mediaQuery.viewInsets.bottom;

    return Consumer<ClientSwitchProvider>(
      builder: (context, provider, child) {
        final isPartner = provider.isPartner;
        final accounts = provider.selectableAccounts;
        final clients = _filteredClients(accounts, provider.masterClientId);

        final sheetTitle = isPartner ? 'Switch Member' : 'Switch User';

        final sheetSubtitle = isPartner
            ? 'Search by client name or client code'
            : 'Search by client name or client code';

        final emptyMessage = isPartner
            ? 'No linked client accounts found.'
            : 'No client accounts found.';

        return SafeArea(
          child: SizedBox(
            // Keep the sheet height stable while filtering. Previously the sheet
            // used only a maxHeight with a min-sized Column, so typing a query
            // that returned fewer rows caused the whole sheet to collapse behind
            // the keyboard (hiding the search field and results).
            height: screenHeight * 0.82,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.max,
                children: [
                  Container(
                    width: 50,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    sheetTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColor.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sheetSubtitle,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColor.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    enabled: !provider.isSwitching,
                    textInputAction: TextInputAction.search,
                    onChanged: (value) {
                      setState(() {
                        _query = value;
                      });
                    },
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: AppColor.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search name or client code',
                      hintStyle: GoogleFonts.poppins(
                        fontSize: 13,
                        color: AppColor.textSecondary,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColor.primary,
                      ),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _query = '';
                                });
                                _searchFocusNode.requestFocus();
                              },
                              icon: const Icon(Icons.close_rounded),
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppColor.divider),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppColor.divider),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppColor.primary,
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (provider.canShowAnyClientSwitch) ...[
                    Material(
                      color: provider.isAllClientsMode
                          ? AppColor.primary.withValues(alpha: 0.09)
                          : const Color(0xFFF5F8FC),
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFDFEAFB),
                          child: Icon(
                            Icons.groups_rounded,
                            color: AppColor.primary,
                          ),
                        ),
                        title: Text(
                          provider.allClientsLabel,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          provider.isPartner
                              ? 'Combined totals for your assigned clients'
                              : 'Combined totals for all clients',
                          style: GoogleFonts.poppins(fontSize: 11),
                        ),
                        trailing: Icon(
                          provider.isAllClientsMode
                              ? Icons.check_circle_rounded
                              : Icons.arrow_forward_ios_rounded,
                          color: AppColor.primary,
                          size: 19,
                        ),
                        enabled: !provider.isSwitching,
                        onTap: () {
                          if (provider.isAllClientsMode) {
                            Navigator.pop(context, false);
                          } else {
                            final changed = provider.selectAllClients();
                            Navigator.pop(context, changed);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (accounts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        emptyMessage,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: AppColor.textSecondary,
                        ),
                      ),
                    )
                  else if (clients.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Column(
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 34,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No client found for "${_query.trim()}"',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppColor.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const ClampingScrollPhysics(),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: EdgeInsets.only(bottom: keyboardInset + 12),
                        itemCount: clients.length,
                        separatorBuilder: (context, index) {
                          return Divider(height: 1, color: AppColor.divider);
                        },
                        itemBuilder: (context, index) {
                          final client = clients[index];
                          final isSelected = provider.isSelected(client);
                          final clientName = (client.name ?? '').trim();
                          final clientCode = (client.ccode ?? '').trim();
                          final isMaster =
                              client.id != null &&
                              client.id == provider.masterClientId;
                          final initial = clientName.isNotEmpty
                              ? clientName[0].toUpperCase()
                              : '?';

                          final subtitleParts = <String>[];
                          if (isMaster) {
                            subtitleParts.add(
                              clientName.isNotEmpty
                                  ? clientName
                                  : 'Return to your own dashboard',
                            );
                          }
                          if (clientCode.isNotEmpty) {
                            subtitleParts.add('Client Code: $clientCode');
                          }

                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            minVerticalPadding: 8,
                            enabled: !provider.isSwitching,
                            onTap: () async {
                              if (provider.isSwitching) return;
                              // Recheck the current mode, not a stale row flag.
                              // In All Clients mode even the retained user-id
                              // must be selectable to return to its Dashboard.
                              if (provider.isSelected(client)) {
                                Navigator.pop(context, false);
                                return;
                              }

                              final changed = isMaster
                                  ? await provider.returnToMaster()
                                  : await provider.selectClient(client);

                              if (changed && context.mounted) {
                                Navigator.pop(context, true);
                              }
                            },
                            leading: CircleAvatar(
                              radius: 22,
                              backgroundColor: AppColor.primary.withValues(
                                alpha: 0.12,
                              ),
                              child: isMaster
                                  ? const Icon(
                                      Icons.person_rounded,
                                      color: AppColor.primary,
                                    )
                                  : Text(
                                      initial,
                                      style: GoogleFonts.poppins(
                                        color: AppColor.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                            title: Text(
                              isMaster
                                  ? 'My Account'
                                  : (clientName.isNotEmpty
                                        ? clientName
                                        : 'Client'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: AppColor.textPrimary,
                              ),
                            ),
                            subtitle: subtitleParts.isNotEmpty
                                ? Text(
                                    subtitleParts.join('  •  '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      color: AppColor.textSecondary,
                                    ),
                                  )
                                : null,
                            trailing:
                                provider.isSwitching &&
                                    client.id == provider.switchingClientId
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColor.primary,
                                    ),
                                  )
                                : AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 250),
                                    child: isSelected
                                        ? const Icon(
                                            Icons.check_circle,
                                            key: ValueKey(true),
                                            color: AppColor.primary,
                                          )
                                        : const Icon(
                                            Icons.radio_button_unchecked,
                                            key: ValueKey(false),
                                            color: Colors.grey,
                                          ),
                                  ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
