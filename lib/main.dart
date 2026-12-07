import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:file_picker/file_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const NexaApp());

const _bg = Color(0xFF080B13);
const _sidebarBg = Color(0xFF0C111C);
const _surface = Color(0xFF111827);
const _surface2 = Color(0xFF172033);
const _line = Color(0xFF263249);
Color _accent = const Color(0xFF8794FF);
const _muted = Color(0xFF8C98AD);
const _green = Color(0xFF5AD6A0);

class NexaApp extends StatelessWidget {
  const NexaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NEXA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _bg,
        fontFamily: 'Segoe UI',
        colorScheme: ColorScheme.dark(primary: _accent, surface: _surface),
        useMaterial3: true,
        splashFactory: InkSparkle.splashFactory,
        tooltipTheme: TooltipThemeData(
          decoration: BoxDecoration(
            color: const Color(0xFF202A40),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _line),
          ),
          textStyle: const TextStyle(fontSize: 11, color: Colors.white),
        ),
        scrollbarTheme: ScrollbarThemeData(
          thumbColor: WidgetStatePropertyAll(_accent.withOpacity(.45)),
          thickness: const WidgetStatePropertyAll(5),
          radius: const Radius.circular(20),
        ),
      ),
      home: const NexaShell(),
    );
  }
}

class NexaShell extends StatefulWidget {
  const NexaShell({super.key});

  @override
  State<NexaShell> createState() => _NexaShellState();
}

class _NexaShellState extends State<NexaShell> with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  final List<_ChatAttachment> _pendingAttachments = [];
  late final AnimationController _pulse;
  int _page = 0;
  bool _thinking = false;
  bool _showTimestamps = true;
  bool _compactMode = false;
  bool _notifications = true;
  bool _soundEffects = false;
  String _accentChoice = 'Violet';
  String _appIconChoice = 'Orbitale';
  final List<_ChatConversation> _conversations = [];
  String? _currentConversationId;
  final List<String> _notificationItems = [];
  int _unreadNotifications = 0;
  bool _preferencesLoaded = false;
  String _historySearch = '';

  void _addNotification(String message) {
    if (!_notifications) return;
    setState(() { _notificationItems.insert(0, message); _unreadNotifications++; });
    if (_soundEffects) SystemSound.play(SystemSoundType.alert);
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notifications = prefs.getBool('notifications') ?? true;
      _soundEffects = prefs.getBool('soundEffects') ?? false;
      _compactMode = prefs.getBool('compactMode') ?? false;
      _showTimestamps = prefs.getBool('showTimestamps') ?? true;
      _accentChoice = prefs.getString('accentChoice') ?? 'Violet';
      _appIconChoice = prefs.getString('appIconChoice') ?? 'Orbitale';
      _accent = _accentFor(_accentChoice);
      _preferencesLoaded = true;
    });
  }

  String _appIconAsset(String choice) => switch (choice) {
    'Nexus' => 'assets/icons/nexa_nexus.svg',
    'Étoile' => 'assets/icons/nexa_star.svg',
    'Éclair' => 'assets/icons/nexa_bolt.svg',
    _ => 'assets/icons/nexa_orbit.svg',
  };

  Color _accentFor(String choice) => switch (choice) {
    'Bleu' => const Color(0xFF48A9FF),
    'Vert' => const Color(0xFF45D6A0),
    'Rose' => const Color(0xFFFF72B6),
    'Orange' => const Color(0xFFFFA34D),
    _ => const Color(0xFF8794FF),
  };

  Future<void> _savePreference(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) await prefs.setBool(key, value);
    if (value is String) await prefs.setString(key, value);
  }

  void _showNotifications() {
    setState(() => _unreadNotifications = 0);
    showDialog<void>(context: context, builder: (context) => AlertDialog(
      backgroundColor: _surface,
      title: const Text('Notifications'),
      content: SizedBox(width: 380, child: _notificationItems.isEmpty
        ? const Text('Aucune notification pour le moment.', style: TextStyle(color: _muted))
        : ListView(shrinkWrap: true, children: _notificationItems.take(20).map((item) => ListTile(
            leading: Icon(Icons.notifications_active_outlined, color: _accent),
            title: Text(item, style: const TextStyle(fontSize: 12)),
          )).toList())),
      actions: [TextButton(onPressed: () { setState(() => _notificationItems.clear()); Navigator.pop(context); }, child: const Text('Effacer')), TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer'))],
    ));
  }
  bool _checkingUpdates = false;
  bool _downloadingUpdate = false;
  bool _updateAvailable = false;
  String _currentVersion = '0.1.0';
  String _latestVersion = '';
  String? _updateError;
  String? _installerUrl;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(seconds: 3))
      ..repeat(reverse: true);
    _loadPreferences();
    _loadConversations();
    _loadVersionAndCheckUpdates();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _loadVersionAndCheckUpdates() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _currentVersion = '${info.version}+${info.buildNumber}');
      await _checkForUpdates();
    } catch (_) {
      // Keep update controls available if version metadata cannot be read.
    }
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdates || !Platform.isWindows) return;
    setState(() {
      _checkingUpdates = true;
      _updateError = null;
    });
    try {
      final info = await PackageInfo.fromPlatform();
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      try {
        final request = await client.getUrl(Uri.parse(
          'https://api.github.com/repos/leoblanchart92-hub/NEXA/releases/latest',
        ));
        request.headers.set(HttpHeaders.userAgentHeader, 'NEXA-Desktop-Updater');
        request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
        final response = await request.close();
        if (response.statusCode != HttpStatus.ok) {
          throw HttpException('GitHub a répondu avec le code ${response.statusCode}.');
        }
        final data = jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;
        final tag = data['tag_name'] as String? ?? '';
        final match = RegExp(r'build-(\d+)').firstMatch(tag);
        if (match == null) throw const FormatException('Version de release non reconnue.');
        final latestBuild = int.parse(match.group(1)!);
        final currentBuild = int.tryParse(info.buildNumber) ?? 0;
        final assets = data['assets'] as List<dynamic>? ?? const [];
        String? setupUrl;
        for (final item in assets) {
          final asset = item as Map<String, dynamic>;
          if (asset['name'] == 'NEXA-Setup.exe') {
            setupUrl = asset['browser_download_url'] as String?;
            break;
          }
        }
        if (latestBuild > currentBuild && setupUrl == null) {
          throw const FormatException('Le Setup de cette version est absent de la Release.');
        }
        if (!mounted) return;
        setState(() {
          _updateAvailable = latestBuild > currentBuild;
          _latestVersion = tag.replaceFirst(RegExp(r'^v'), '');
          _installerUrl = setupUrl;
        });
      } finally {
        client.close(force: true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _updateError = error.toString());
    } finally {
      if (mounted) setState(() => _checkingUpdates = false);
    }
  }

  Future<void> _downloadAndInstallUpdate() async {
    final url = _installerUrl;
    if (url == null || _downloadingUpdate) return;
    setState(() {
      _downloadingUpdate = true;
      _updateError = null;
    });
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
      late final List<int> bytes;
      try {
        final request = await client.getUrl(Uri.parse(url));
        request.headers.set(HttpHeaders.userAgentHeader, 'NEXA-Desktop-Updater');
        final response = await request.close();
        if (response.statusCode != HttpStatus.ok) {
          throw HttpException('Téléchargement impossible (code ${response.statusCode}).');
        }
        bytes = await response.fold<List<int>>(<int>[], (buffer, chunk) => buffer..addAll(chunk));
      } finally {
        client.close(force: true);
      }
      final installer = File('${Directory.systemTemp.path}${Platform.pathSeparator}NEXA-Setup-update.exe');
      await installer.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Téléchargement terminé. L’installateur va démarrer.')),
      );
      await Process.start(installer.path, [], mode: ProcessStartMode.detached);
      exit(0);
    } catch (error) {
      if (mounted) setState(() => _updateError = error.toString());
    } finally {
      if (mounted) setState(() => _downloadingUpdate = false);
    }
  }

  Future<void> _loadConversations() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('chatConversations');
    if (raw == null || raw.isEmpty || !mounted) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final loaded = decoded.map((item) => _ChatConversation.fromMap(item as Map<String, dynamic>)).toList()
        ..sort((a, b) { if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1; return b.updatedAt.compareTo(a.updatedAt); });
      if (mounted) setState(() => _conversations..clear()..addAll(loaded));
    } catch (_) {
      // Ignore corrupted history and keep the interface available.
    }
  }


  Future<void> _pickFiles() async {
    if (_thinking) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
        withData: false,
      );
      if (result == null || !mounted) return;
      final additions = result.files
          .where((file) => file.path != null && file.path!.isNotEmpty)
          .map((file) => _ChatAttachment(name: file.name, path: file.path!, size: file.size))
          .toList();
      if (additions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible de récupérer le chemin de ce fichier.')),
        );
        return;
      }
      setState(() {
        for (final attachment in additions) {
          if (!_pendingAttachments.any((item) => item.path == attachment.path)) {
            _pendingAttachments.add(attachment);
          }
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible d’ajouter les fichiers : $error')),
      );
    }
  }

  void _removePendingAttachment(_ChatAttachment attachment) {
    setState(() => _pendingAttachments.removeWhere((item) => item.path == attachment.path));
  }

  Future<void> _persistConversations() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('chatConversations', jsonEncode(_conversations.map((item) => item.toMap()).toList()));
  }

  Future<void> _saveCurrentConversation() async {
    if (_messages.isEmpty) return;
    final id = _currentConversationId ?? DateTime.now().microsecondsSinceEpoch.toString();
    _currentConversationId = id;
    final firstMessage = _messages.firstWhere((message) => message.isUser, orElse: () => _messages.first);
    final first = firstMessage.text.isNotEmpty
        ? firstMessage.text
        : (firstMessage.attachments.isNotEmpty ? firstMessage.attachments.first.name : 'Fichier joint');
    final generatedTitle = first.length > 48 ? '${first.substring(0, 48)}…' : first;
    final index = _conversations.indexWhere((item) => item.id == id);
    final previous = index >= 0 ? _conversations[index] : null;
    final conversation = _ChatConversation(
      id: id,
      title: previous?.title ?? generatedTitle,
      updatedAt: DateTime.now(),
      messages: List<_ChatMessage>.from(_messages),
      isPinned: previous?.isPinned ?? false,
      category: previous?.category ?? 'Général',
    );
    if (index >= 0) {
      _conversations[index] = conversation;
    } else {
      _conversations.insert(0, conversation);
    }
    _conversations.sort((a, b) { if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1; return b.updatedAt.compareTo(a.updatedAt); });
    await _persistConversations();
    if (mounted) setState(() {});
  }

  void _newConversation() {
    setState(() {
      _messages.clear();
      _pendingAttachments.clear();
      _currentConversationId = null;
      _thinking = false;
      _page = 0;
    });
    _controller.clear();
  }

  void _openConversation(_ChatConversation conversation) {
    setState(() {
      _currentConversationId = conversation.id;
      _messages..clear()..addAll(conversation.messages);
      _pendingAttachments.clear();
      _thinking = false;
      _page = 0;
    });
    _scrollToBottom();
  }

  Future<void> _deleteConversation(_ChatConversation conversation) async {
    setState(() => _conversations.removeWhere((item) => item.id == conversation.id));
    if (_currentConversationId == conversation.id) _newConversation();
    await _persistConversations();
  }


  Future<void> _renameConversation(_ChatConversation conversation) async {
    final controller = TextEditingController(text: conversation.title);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Renommer la conversation'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(hintText: 'Nom de la conversation'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Enregistrer')),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    final index = _conversations.indexWhere((item) => item.id == conversation.id);
    if (index < 0) return;
    setState(() => _conversations[index] = _conversations[index].copyWith(title: name));
    await _persistConversations();
  }

  Future<void> _changeConversationCategory(_ChatConversation conversation) async {
    const categories = ['Général', 'Travail', 'Personnel', 'Projets', 'Idées'];
    final category = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: _surface,
        title: const Text('Classer la conversation'),
        children: categories.map((item) => SimpleDialogOption(
          onPressed: () => Navigator.pop(dialogContext, item),
          child: Row(children: [
            Icon(item == conversation.category ? Icons.radio_button_checked : Icons.radio_button_off, color: _accent, size: 18),
            const SizedBox(width: 10),
            Text(item),
          ]),
        )).toList(),
      ),
    );
    if (category == null) return;
    final index = _conversations.indexWhere((item) => item.id == conversation.id);
    if (index < 0) return;
    setState(() {
      _conversations[index] = _conversations[index].copyWith(category: category);
      _conversations.sort((a, b) { if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1; return b.updatedAt.compareTo(a.updatedAt); });
    });
    await _persistConversations();
  }

  Future<void> _toggleConversationPinned(_ChatConversation conversation) async {
    final index = _conversations.indexWhere((item) => item.id == conversation.id);
    if (index < 0) return;
    setState(() {
      _conversations[index] = _conversations[index].copyWith(isPinned: !conversation.isPinned);
      _conversations.sort((a, b) { if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1; return b.updatedAt.compareTo(a.updatedAt); });
    });
    await _persistConversations();
  }

  Future<void> _exportConversation(_ChatConversation conversation, {required bool asPdf}) async {
    try {
      final buffer = StringBuffer()
        ..writeln(conversation.title)
        ..writeln('Catégorie : ${conversation.category}')
        ..writeln('Date : ${_formatConversationDate(conversation.updatedAt)}')
        ..writeln(List.filled(58, '=').join())
        ..writeln();
      for (final message in conversation.messages) {
        buffer.writeln(message.isUser ? 'VOUS' : 'NEXA');
        if (message.text.isNotEmpty) buffer.writeln(message.text);
        for (final attachment in message.attachments) {
          buffer.writeln('Fichier joint : ${attachment.name} (${_formatFileSize(attachment.size)})');
        }
        buffer.writeln();
      }
      final fileName = conversation.title
          .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
          .replaceAll(RegExp(r'\s+'), '_');
      Uint8List bytes;
      String extension;
      if (asPdf) {
        final document = pw.Document();
        document.addPage(pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(42),
          build: (context) => [
            pw.Text(conversation.title, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 8),
            pw.Text('Catégorie : ${conversation.category} • ${_formatConversationDate(conversation.updatedAt)}'),
            pw.Divider(),
            ...conversation.messages.expand((message) => [
              pw.SizedBox(height: 12),
              pw.Text(message.isUser ? 'VOUS' : 'NEXA', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
              if (message.text.isNotEmpty) pw.Padding(padding: const pw.EdgeInsets.only(top: 4), child: pw.Text(message.text, style: const pw.TextStyle(fontSize: 10))),
              ...message.attachments.map((attachment) => pw.Text('Fichier joint : ${attachment.name} (${_formatFileSize(attachment.size)})', style: const pw.TextStyle(fontSize: 9))),
            ]),
          ],
        ));
        bytes = await document.save();
        extension = 'pdf';
      } else {
        bytes = Uint8List.fromList(utf8.encode(buffer.toString()));
        extension = 'txt';
      }
      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Exporter la conversation',
        fileName: '$fileName.$extension',
        type: FileType.custom,
        allowedExtensions: [extension],
        bytes: bytes,
      );
      if (!mounted || savedPath == null) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Conversation exportée : $savedPath')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Échec de l’export : $error')));
    }
  }

  void _send([String? suggestion]) {
    final text = (suggestion ?? _controller.text).trim();
    if ((text.isEmpty && _pendingAttachments.isEmpty) || _thinking) return;
    final attachments = List<_ChatAttachment>.from(_pendingAttachments);
    setState(() {
      _messages.add(_ChatMessage(text: text, isUser: true, attachments: attachments));
      _pendingAttachments.clear();
      _controller.clear();
      _thinking = true;
      _page = 0;
    });
    _saveCurrentConversation();
    Timer(const Duration(milliseconds: 850), () {
      if (!mounted) return;
      setState(() {
        _thinking = false;
        _messages.add(const _ChatMessage(
          text: 'Mon interface est prête ! Les fichiers sont bien associés à ce message sur cet appareil. La lecture et l’analyse de leurs contenus seront disponibles lorsque le moteur d’intelligence artificielle sera connecté.',
          isUser: false,
        ));
      });
      _saveCurrentConversation();
      _scrollToBottom();
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_bg, Color(0xFF0B1020), _bg],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -190,
              right: -130,
              child: IgnorePointer(
                child: Container(
                  width: 440,
                  height: 440,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [_accent.withOpacity(.13), Colors.transparent],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -250,
              left: 100,
              child: IgnorePointer(
                child: Container(
                  width: 480,
                  height: 480,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [const Color(0xFF5368D8).withOpacity(.09), Colors.transparent],
                    ),
                  ),
                ),
              ),
            ),
            LayoutBuilder(builder: (context, constraints) {
              final compact = constraints.maxWidth < 850;
              return Row(
                children: [
                  if (!compact) _sidebar(),
                  Expanded(
                    child: Column(
                      children: [
                        _topBar(compact),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 260),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            child: KeyedSubtree(
                              key: ValueKey<int>(_page),
                              child: _page == 0 ? _assistant() : _secondaryPage(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _sidebar() {
    return Container(
      width: 250,
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_sidebarBg, Color(0xFF090E18)],
        ),
        border: Border(right: BorderSide(color: _line, width: .6)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _BrandMark(size: 39, animation: _pulse, asset: _appIconAsset(_appIconChoice)),
          const SizedBox(width: 11),
          const Text('NEXA', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 3)),
          const Spacer(),
          const Icon(Icons.keyboard_double_arrow_left, size: 18, color: _muted),
        ]),
        const SizedBox(height: 38),
        _sideLabel('ESPACE DE TRAVAIL'),
        const SizedBox(height: 12),
        _nav(Icons.chat_bubble_outline, 'Nouvelle discussion', 0),
        _nav(Icons.history_rounded, 'Historique', 1),
        _nav(Icons.folder_open_outlined, 'Mes fichiers', 2),
        const SizedBox(height: 29),
        _sideLabel('PRÉFÉRENCES'),
        const SizedBox(height: 12),
        _nav(Icons.tune_rounded, 'Paramètres', 3),
        const Spacer(),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF192342), Color(0xFF111A2B)]),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xFF303D62)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.auto_awesome, color: _accent, size: 16),
              SizedBox(width: 8),
              Text('NEXA en évolution', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ]),
            SizedBox(height: 8),
            Text('Votre espace IA personnel prend forme.', style: TextStyle(fontSize: 11, height: 1.4, color: _muted)),
          ]),
        ),
        const SizedBox(height: 16),
        const Divider(color: _line),
        const SizedBox(height: 10),
        const Row(children: [
          CircleAvatar(radius: 17, backgroundColor: Color(0xFF293654), child: Icon(Icons.person_outline, size: 18)),
          SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Mon espace', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            Text('Compte local', style: TextStyle(fontSize: 10, color: _muted)),
          ]),
          Spacer(),
          Icon(Icons.more_horiz, color: _muted),
        ]),
      ]),
    );
  }

  Widget _sideLabel(String value) => Text(value, style: const TextStyle(color: Color(0xFF68758C), fontSize: 9, letterSpacing: 1.5, fontWeight: FontWeight.w800));

  Widget _nav(IconData icon, String label, int index) {
    final active = _page == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () {
          if (index == 0) {
            _newConversation();
          } else {
            setState(() => _page = index);
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            gradient: active
                ? LinearGradient(
                    colors: [_accent.withOpacity(.20), const Color(0xFF202B4C)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  )
                : null,
            color: active ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: active ? _accent.withOpacity(.38) : Colors.transparent),
            boxShadow: active
                ? [BoxShadow(color: _accent.withOpacity(.08), blurRadius: 16, spreadRadius: 1)]
                : const [],
          ),
          child: Row(children: [
            Icon(icon, size: 17, color: active ? _accent : _muted),
            const SizedBox(width: 11),
            Text(label, style: TextStyle(fontSize: 12, color: active ? Colors.white : _muted, fontWeight: active ? FontWeight.w600 : FontWeight.w400)),
          ]),
        ),
      ),
    );
  }

  Widget _topBar(bool compact) {
    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 25),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_surface.withOpacity(.38), Colors.transparent],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: const Border(bottom: BorderSide(color: _line, width: .6)),
      ),
      child: Row(children: [
        if (compact) ...[
          _BrandMark(size: 32, animation: _pulse, asset: _appIconAsset(_appIconChoice)),
          const SizedBox(width: 9),
          const Text('NEXA', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2)),
          const SizedBox(width: 18),
        ],
        Text(_pageTitle(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(color: const Color(0xFF10251F), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF23513F))),
          child: const Row(children: [
            Icon(Icons.circle, size: 7, color: _green),
            SizedBox(width: 7),
            Text('Interface active', style: TextStyle(fontSize: 10, color: Color(0xFF9ADFC1))),
          ]),
        ),
        const SizedBox(width: 12),
        Stack(clipBehavior: Clip.none, children: [IconButton(onPressed: _showNotifications, tooltip: 'Notifications', icon: const Icon(Icons.notifications_none, color: _muted, size: 20)), if (_unreadNotifications > 0) Positioned(right: 5, top: 4, child: Container(padding: const EdgeInsets.all(3), decoration: const BoxDecoration(color: Color(0xFFFF6B78), shape: BoxShape.circle), child: Text('$_unreadNotifications', style: const TextStyle(fontSize: 8, color: Colors.white))))]),
      ]),
    );
  }

  String _pageTitle() => switch (_page) { 1 => 'Historique', 2 => 'Mes fichiers', 3 => 'Paramètres', _ => 'Assistant' };

  Widget _assistant() {
    final hasMessages = _messages.isNotEmpty;
    return Column(children: [
      Expanded(
        child: hasMessages ? _conversation() : _welcome(),
      ),
      _composer(),
    ]);
  }

  Widget _welcome() {
    return LayoutBuilder(builder: (context, size) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: size.maxHeight - 50),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, child) => Container(
                    width: 104 + _pulse.value * 8,
                    height: 104 + _pulse.value * 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [const Color(0xFF394A91).withOpacity(.65), const Color(0xFF18213D).withOpacity(.2)]),
                      boxShadow: [BoxShadow(color: _accent.withOpacity(.12 + _pulse.value * .12), blurRadius: 45, spreadRadius: 4)],
                      border: Border.all(color: _accent.withOpacity(.35), width: 1),
                    ),
                    child: child,
                  ),
                  child: SvgPicture.asset(_appIconAsset(_appIconChoice), fit: BoxFit.contain),
                ),
                const SizedBox(height: 30),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _accent.withOpacity(.09),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: _accent.withOpacity(.24)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome, size: 12, color: _accent),
                      const SizedBox(width: 7),
                      Text(
                        'NEXA DESKTOP EXPERIENCE',
                        style: TextStyle(fontSize: 9, letterSpacing: 1.5, fontWeight: FontWeight.w800, color: _accent),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: [Colors.white, Color.lerp(Colors.white, _accent, .75)!],
                  ).createShader(bounds),
                  child: const Text(
                    'L’intelligence, à votre façon.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 31, fontWeight: FontWeight.w800, letterSpacing: -.9, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 11),
                const Text('Bienvenue dans votre nouvel espace personnel.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: _muted)),
                const SizedBox(height: 42),
                Align(alignment: Alignment.centerLeft, child: Text('COMMENCEZ PAR QUELQUE CHOSE', style: TextStyle(color: _muted, fontSize: 9, letterSpacing: 1.6, fontWeight: FontWeight.w800))),
                const SizedBox(height: 14),
                Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
                  _PromptCard(icon: Icons.lightbulb_outline, title: 'Explorer une idée', subtitle: 'Faire émerger un projet', onTap: () => _send('Aide-moi à trouver une idée de projet.')),
                  _PromptCard(icon: Icons.code_rounded, title: 'Créer du code', subtitle: 'Développer une application', onTap: () => _send('Aide-moi à créer une application.')),
                  _PromptCard(icon: Icons.edit_note_rounded, title: 'Écrire quelque chose', subtitle: 'Rédiger et améliorer un texte', onTap: () => _send('Aide-moi à rédiger un texte.')),
                ]),
                const SizedBox(height: 28),
                const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.shield_outlined, size: 14, color: _muted),
                  SizedBox(width: 7),
                  Text('Un espace conçu pour vous.', style: TextStyle(fontSize: 11, color: _muted)),
                ]),
              ]),
            ),
          ),
        ),
      );
    });
  }

  Widget _conversation() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      itemCount: _messages.length + (_thinking ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
          return const _ThinkingIndicator();
        }
        final message = _messages[index];
        return _MessageBubble(message: message);
      },
    );
  }

  Widget _composer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00080B13), _bg]),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 9, 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [_surface, const Color(0xFF101827)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _accent.withOpacity(.20)),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(.24), blurRadius: 28, offset: const Offset(0, 9)),
                BoxShadow(color: _accent.withOpacity(.045), blurRadius: 22, spreadRadius: 1),
              ],
            ),
            child: Column(children: [
              TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 5,
                onSubmitted: (_) => _send(),
                decoration: const InputDecoration(
                  hintText: 'Écrivez votre message à NEXA...',
                  hintStyle: TextStyle(color: Color(0xFF68758B), fontSize: 13),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
              if (_pendingAttachments.isNotEmpty) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: _pendingAttachments.map((attachment) => Container(
                      constraints: const BoxConstraints(maxWidth: 250),
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF202B45),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: _line),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(_fileIcon(attachment.name), size: 15, color: _accent),
                        const SizedBox(width: 6),
                        Flexible(child: Text(attachment.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10))),
                        const SizedBox(width: 5),
                        Text(_formatFileSize(attachment.size), style: const TextStyle(fontSize: 9, color: _muted)),
                        const SizedBox(width: 3),
                        InkWell(
                          onTap: () => _removePendingAttachment(attachment),
                          child: const Icon(Icons.close, size: 14, color: _muted),
                        ),
                      ]),
                    )).toList(),
                  ),
                ),
              ],
              Row(children: [
                IconButton(onPressed: _pickFiles, tooltip: 'Joindre un ou plusieurs fichiers', icon: const Icon(Icons.add_circle_outline, color: _muted, size: 19)),
                IconButton(onPressed: () {}, tooltip: 'Mode vocal (bientôt)', icon: const Icon(Icons.graphic_eq, color: _muted, size: 19)),
                const Spacer(),
                const Text('ENTRÉE POUR ENVOYER', style: TextStyle(fontSize: 8, color: Color(0xFF69758A), letterSpacing: 1)),
                const SizedBox(width: 12),
                Material(
                  color: _accent,
                  borderRadius: BorderRadius.circular(11),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: _send,
                    child: const Padding(padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Icon(Icons.arrow_upward_rounded, size: 18, color: Colors.white)),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }


  Widget _historyPage() {
    final query = _historySearch.trim().toLowerCase();
    final filtered = _conversations.where((conversation) {
      if (query.isEmpty) return true;
      return conversation.title.toLowerCase().contains(query) ||
          conversation.category.toLowerCase().contains(query) ||
          conversation.messages.any((message) => message.text.toLowerCase().contains(query));
    }).toList();
    final pinned = filtered.where((item) => item.isPinned).toList();
    final others = filtered.where((item) => !item.isPinned).toList();
    return Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Historique des conversations', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
            SizedBox(height: 7),
            Text('Recherche, classement et export de tes discussions.', style: TextStyle(color: _muted, fontSize: 12)),
          ])),
          FilledButton.icon(onPressed: _newConversation, icon: const Icon(Icons.add, size: 17), label: const Text('Nouvelle')),
        ]),
        const SizedBox(height: 18),
        TextField(
          onChanged: (value) => setState(() => _historySearch = value),
          decoration: InputDecoration(
            hintText: 'Rechercher un titre, un message ou une catégorie...',
            prefixIcon: const Icon(Icons.search, size: 19),
            suffixIcon: _historySearch.isEmpty ? null : IconButton(icon: const Icon(Icons.close, size: 17), onPressed: () => setState(() => _historySearch = '')),
            filled: true, fillColor: _surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: _line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: _line)),
          ),
        ),
        const SizedBox(height: 14),
        Expanded(child: filtered.isEmpty
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(query.isEmpty ? Icons.forum_outlined : Icons.search_off_rounded, size: 42, color: _accent),
              const SizedBox(height: 12),
              Text(query.isEmpty ? 'Aucune conversation enregistrée' : 'Aucun résultat', style: const TextStyle(color: _muted)),
              const SizedBox(height: 5),
              Text(query.isEmpty ? 'Tes prochaines discussions apparaîtront ici.' : 'Essaie avec un autre mot-clé.', style: const TextStyle(color: _muted, fontSize: 11)),
            ]))
          : ListView(
              children: [
                if (pinned.isNotEmpty) ...[
                  _historySectionLabel('ÉPINGLÉES', Icons.push_pin_outlined),
                  ...pinned.map(_conversationTile),
                ],
                if (others.isNotEmpty) ...[
                  _historySectionLabel(pinned.isEmpty ? 'CONVERSATIONS' : 'AUTRES CONVERSATIONS', Icons.forum_outlined),
                  ...others.map(_conversationTile),
                ],
              ],
            ),
        ),
        OutlinedButton.icon(onPressed: () => setState(() => _page = 0), icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Retour à l’assistant')),
      ])),
    ));
  }

  Widget _historySectionLabel(String label, IconData icon) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 12, 2, 9),
    child: Row(children: [
      Icon(icon, size: 14, color: _accent),
      const SizedBox(width: 8),
      Text(label, style: const TextStyle(fontSize: 9, letterSpacing: 1.4, fontWeight: FontWeight.w800, color: _muted)),
    ]),
  );

  Widget _conversationTile(_ChatConversation conversation) {
    final active = conversation.id == _currentConversationId;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: active ? const Color(0xFF1B2740) : _surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: active ? _accent.withOpacity(.55) : _line),
      ),
      child: ListTile(
        onTap: () => _openConversation(conversation),
        leading: Icon(conversation.isPinned ? Icons.push_pin_rounded : Icons.forum_outlined, color: _accent, size: 20),
        title: Text(conversation.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(spacing: 7, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('${conversation.messages.length} messages', style: const TextStyle(fontSize: 10, color: _muted)),
            const Text('•', style: TextStyle(fontSize: 10, color: _muted)),
            Text(_formatConversationDate(conversation.updatedAt), style: const TextStyle(fontSize: 10, color: _muted)),
            Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: _accent.withOpacity(.10), borderRadius: BorderRadius.circular(20)), child: Text(conversation.category, style: TextStyle(fontSize: 9, color: _accent))),
          ]),
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Actions de la conversation',
          icon: const Icon(Icons.more_horiz, color: _muted),
          onSelected: (action) {
            switch (action) {
              case 'rename': _renameConversation(conversation); break;
              case 'pin': _toggleConversationPinned(conversation); break;
              case 'category': _changeConversationCategory(conversation); break;
              case 'txt': _exportConversation(conversation, asPdf: false); break;
              case 'pdf': _exportConversation(conversation, asPdf: true); break;
              case 'delete': _deleteConversation(conversation); break;
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'rename', child: ListTile(dense: true, leading: Icon(Icons.edit_outlined), title: Text('Renommer'))),
            PopupMenuItem(value: 'pin', child: ListTile(dense: true, leading: Icon(conversation.isPinned ? Icons.push_pin : Icons.push_pin_outlined), title: Text(conversation.isPinned ? 'Désépingler' : 'Épingler'))),
            const PopupMenuItem(value: 'category', child: ListTile(dense: true, leading: Icon(Icons.folder_outlined), title: Text('Changer la catégorie'))),
            const PopupMenuDivider(),
            const PopupMenuItem(value: 'txt', child: ListTile(dense: true, leading: Icon(Icons.description_outlined), title: Text('Exporter en TXT'))),
            const PopupMenuItem(value: 'pdf', child: ListTile(dense: true, leading: Icon(Icons.picture_as_pdf_outlined), title: Text('Exporter en PDF'))),
            const PopupMenuDivider(),
            const PopupMenuItem(value: 'delete', child: ListTile(dense: true, leading: Icon(Icons.delete_outline, color: Color(0xFFFF8B96)), title: Text('Supprimer'))),
          ],
        ),
      ),
    );
  }

  Widget _secondaryPage() {
    if (_page == 1) {
      return _historyPage();
    }
    if (_page == 2) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 76, height: 76, decoration: BoxDecoration(color: _surface2, borderRadius: BorderRadius.circular(24), border: Border.all(color: _line)), child: Icon(Icons.folder_open_rounded, size: 32, color: _accent)),
        const SizedBox(height: 22),
        const Text('Votre bibliothèque', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
        const SizedBox(height: 9),
        const Text('La gestion et l’importation de fichiers seront ajoutées dans une prochaine version.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: _muted)),
        const SizedBox(height: 18),
        OutlinedButton.icon(onPressed: () => setState(() => _page = 0), icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Retour à l’assistant')),
      ])));
    }
    return Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: ListView(padding: const EdgeInsets.all(25), shrinkWrap: true, children: [
        const Text('Paramètres', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 7),
        const Text('Personnalisez votre espace de travail.', style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 22),
        const Text('APPARENCE', style: TextStyle(fontSize: 9, color: _muted, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Container(decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)), child: Column(children: [
          ListTile(
            leading: Icon(Icons.palette_outlined, color: _accent),
            title: const Text('Couleur d’accentuation', style: TextStyle(fontSize: 12)),
            subtitle: const Text('Appliquée immédiatement à toute l’interface', style: TextStyle(fontSize: 10, color: _muted)),
            trailing: DropdownButton<String>(
              value: _accentChoice, underline: const SizedBox(),
              items: const [DropdownMenuItem(value: 'Violet', child: Text('Violet')), DropdownMenuItem(value: 'Bleu', child: Text('Bleu')), DropdownMenuItem(value: 'Vert', child: Text('Vert')), DropdownMenuItem(value: 'Rose', child: Text('Rose')), DropdownMenuItem(value: 'Orange', child: Text('Orange'))],
              onChanged: (value) { final choice = value ?? 'Violet'; setState(() { _accentChoice = choice; _accent = _accentFor(choice); }); _savePreference('accentChoice', choice); },
            ),
          ),
          const Divider(height: 1, color: _line),
          SwitchListTile(value: _compactMode, onChanged: (v) { setState(() => _compactMode = v); _savePreference('compactMode', v); }, secondary: Icon(Icons.view_compact_outlined, color: _accent), title: const Text('Mode compact', style: TextStyle(fontSize: 12)), subtitle: const Text('Réduire les espacements', style: TextStyle(fontSize: 10, color: _muted))),
          const Divider(height: 1, color: _line),
          SwitchListTile(value: _showTimestamps, onChanged: (v) { setState(() => _showTimestamps = v); _savePreference('showTimestamps', v); }, secondary: Icon(Icons.schedule, color: _accent), title: const Text('Afficher les heures', style: TextStyle(fontSize: 12))),
        ])),
        const SizedBox(height: 20),
        const Text('ICÔNE DE L’APPLICATION', style: TextStyle(fontSize: 9, color: _muted, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Container(decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)), child: ListTile(
          leading: SizedBox(width: 42, height: 42, child: SvgPicture.asset(_appIconAsset(_appIconChoice))),
          title: const Text('Style du logo NEXA', style: TextStyle(fontSize: 12)),
          subtitle: const Text('Choisis le symbole affiché dans l’application', style: TextStyle(fontSize: 10, color: _muted)),
          trailing: DropdownButton<String>(
            value: _appIconChoice, underline: const SizedBox(),
            items: const [
              DropdownMenuItem(value: 'Orbitale', child: Text('Orbitale')),
              DropdownMenuItem(value: 'Nexus', child: Text('Nexus N')),
              DropdownMenuItem(value: 'Étoile', child: Text('Étoile')),
              DropdownMenuItem(value: 'Éclair', child: Text('Éclair')),
            ],
            onChanged: (value) {
              final choice = value ?? 'Orbitale';
              setState(() => _appIconChoice = choice);
              _savePreference('appIconChoice', choice);
            },
          ),
        )),
        const SizedBox(height: 20),
        const Text('NOTIFICATIONS', style: TextStyle(fontSize: 9, color: _muted, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Container(decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)), child: Column(children: [
          SwitchListTile(value: _notifications, onChanged: (v) { setState(() => _notifications = v); _savePreference('notifications', v); }, secondary: Icon(Icons.notifications_none, color: _accent), title: const Text('Notifications', style: TextStyle(fontSize: 12))),
          const Divider(height: 1, color: _line),
          SwitchListTile(value: _soundEffects, onChanged: (v) { setState(() => _soundEffects = v); _savePreference('soundEffects', v); }, secondary: Icon(Icons.volume_up_outlined, color: _accent), title: const Text('Sons de l’interface', style: TextStyle(fontSize: 12))),
        ])),
        const SizedBox(height: 20),
        const Text('MISES À JOUR', style: TextStyle(fontSize: 9, color: _muted, letterSpacing: 1.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.system_update_alt, color: _accent),
              const SizedBox(width: 10),
              const Expanded(child: Text('Mise à jour de NEXA', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
              if (_checkingUpdates) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ]),
            const SizedBox(height: 9),
            Text('Version installée : ${_currentVersion}', style: const TextStyle(fontSize: 10, color: _muted)),
            if (_updateAvailable) ...[
              const SizedBox(height: 6),
              Text('Nouvelle version disponible : ${_latestVersion}', style: const TextStyle(fontSize: 11, color: _green, fontWeight: FontWeight.w600)),
            ] else if (!_checkingUpdates && _updateError == null) ...[
              const SizedBox(height: 6),
              const Text('NEXA est à jour.', style: TextStyle(fontSize: 11, color: _green)),
            ],
            if (_updateError != null) ...[
              const SizedBox(height: 7),
              Text('Erreur : ${_updateError}', style: const TextStyle(fontSize: 10, color: Color(0xFFFF9B9B))),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 9, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: _checkingUpdates || _downloadingUpdate ? null : () => _checkForUpdates(),
                icon: const Icon(Icons.refresh, size: 15),
                label: const Text('Rechercher'),
              ),
              if (_updateAvailable)
                FilledButton.icon(
                  onPressed: _downloadingUpdate ? null : _downloadAndInstallUpdate,
                  icon: _downloadingUpdate
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.download, size: 15),
                  label: Text(_downloadingUpdate ? 'Téléchargement...' : 'Installer la mise à jour'),
                ),
            ]),
            const SizedBox(height: 5),
            const Text('Les mises à jour sont téléchargées depuis les Releases officielles de NEXA.', style: TextStyle(fontSize: 9, color: _muted)),
          ]),
        ),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)), child: Row(children: [
          Icon(Icons.info_outline, color: _accent), const SizedBox(width: 12),
          Expanded(child: Text('NEXA Desktop • Version ${_currentVersion}\nLes préférences sont enregistrées sur cet appareil.', style: const TextStyle(fontSize: 11, color: _muted, height: 1.6))),
        ])),
        const SizedBox(height: 16),
        OutlinedButton.icon(onPressed: () => setState(() => _page = 0), icon: const Icon(Icons.arrow_back, size: 16), label: const Text('Retour à l’assistant')),
      ]),
    ));
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.size, required this.animation, required this.asset});
  final double size;
  final Animation<double> animation;
  final String asset;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .31),
          gradient: LinearGradient(colors: [Color.lerp(const Color(0xFFB5BCFF), _accent, animation.value)!, const Color(0xFF4F5DCB)]),
          boxShadow: [BoxShadow(color: _accent.withOpacity(.15 + animation.value * .18), blurRadius: 15)],
        ),
        child: Padding(padding: EdgeInsets.all(size * .12), child: SvgPicture.asset(asset, fit: BoxFit.contain)),
      ),
    );
  }
}

class _PromptCard extends StatefulWidget {
  const _PromptCard({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  State<_PromptCard> createState() => _PromptCardState();
}

class _PromptCardState extends State<_PromptCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(15),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 245,
          padding: const EdgeInsets.all(16),
          transform: Matrix4.translationValues(0, _hover ? -4 : 0, 0),
          decoration: BoxDecoration(
            color: _hover ? const Color(0xFF1B2740) : _surface,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _hover ? const Color(0xFF5262A1) : _line),
          ),
          child: Row(children: [
            Container(width: 39, height: 39, decoration: BoxDecoration(color: const Color(0xFF242F55), borderRadius: BorderRadius.circular(11)), child: Icon(widget.icon, color: _accent, size: 19)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(widget.subtitle, style: const TextStyle(fontSize: 10, color: _muted)),
            ])),
            const Icon(Icons.arrow_outward, size: 13, color: _muted),
          ]),
        ),
      ),
    );
  }
}

class _ChatAttachment {
  const _ChatAttachment({required this.name, required this.path, required this.size});

  final String name;
  final String path;
  final int size;

  Map<String, dynamic> toMap() => {'name': name, 'path': path, 'size': size};

  factory _ChatAttachment.fromMap(Map<String, dynamic> map) => _ChatAttachment(
    name: map['name'] as String? ?? 'Fichier',
    path: map['path'] as String? ?? '',
    size: map['size'] as int? ?? 0,
  );
}

class _ChatMessage {
  const _ChatMessage({required this.text, required this.isUser, this.attachments = const []});
  final String text;
  final bool isUser;
  final List<_ChatAttachment> attachments;

  Map<String, dynamic> toMap() => {
    'text': text,
    'isUser': isUser,
    'attachments': attachments.map((attachment) => attachment.toMap()).toList(),
  };

  factory _ChatMessage.fromMap(Map<String, dynamic> map) => _ChatMessage(
    text: map['text'] as String? ?? '',
    isUser: map['isUser'] as bool? ?? false,
    attachments: (map['attachments'] as List<dynamic>? ?? const [])
        .map((item) => _ChatAttachment.fromMap(item as Map<String, dynamic>))
        .toList(),
  );
}

IconData _fileIcon(String name) {
  final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  if (['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'svg'].contains(extension)) return Icons.image_outlined;
  if (['mp3', 'wav', 'ogg', 'flac', 'm4a'].contains(extension)) return Icons.audio_file_outlined;
  if (['mp4', 'mov', 'avi', 'mkv', 'webm'].contains(extension)) return Icons.video_file_outlined;
  if (extension == 'pdf') return Icons.picture_as_pdf_outlined;
  if (['doc', 'docx', 'odt', 'rtf', 'txt', 'md'].contains(extension)) return Icons.description_outlined;
  if (['xls', 'xlsx', 'csv', 'ods'].contains(extension)) return Icons.table_chart_outlined;
  if (['zip', 'rar', '7z', 'tar', 'gz'].contains(extension)) return Icons.folder_zip_outlined;
  if (['dart', 'py', 'js', 'ts', 'html', 'css', 'json', 'xml', 'yaml', 'yml', 'java', 'cpp', 'c', 'cs', 'php', 'sql'].contains(extension)) return Icons.code_rounded;
  return Icons.insert_drive_file_outlined;
}

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes o';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} Ko';
  if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} Go';
}

class _ChatConversation {
  const _ChatConversation({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.messages,
    this.isPinned = false,
    this.category = 'Général',
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final List<_ChatMessage> messages;
  final bool isPinned;
  final String category;

  _ChatConversation copyWith({String? title, bool? isPinned, String? category}) => _ChatConversation(
    id: id,
    title: title ?? this.title,
    updatedAt: updatedAt,
    messages: messages,
    isPinned: isPinned ?? this.isPinned,
    category: category ?? this.category,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'updatedAt': updatedAt.toIso8601String(),
    'messages': messages.map((message) => message.toMap()).toList(),
    'isPinned': isPinned,
    'category': category,
  };

  factory _ChatConversation.fromMap(Map<String, dynamic> map) => _ChatConversation(
    id: map['id'] as String,
    title: map['title'] as String? ?? 'Conversation',
    updatedAt: DateTime.tryParse(map['updatedAt'] as String? ?? '') ?? DateTime.now(),
    messages: (map['messages'] as List<dynamic>? ?? const [])
        .map((item) => _ChatMessage.fromMap(item as Map<String, dynamic>))
        .toList(),
    isPinned: map['isPinned'] as bool? ?? false,
    category: map['category'] as String? ?? 'Général',
  );
}

String _formatConversationDate(DateTime date) {
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day/$month/${local.year} à $hour:$minute';
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});
  final _ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final user = message.isUser;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(
        mainAxisAlignment: user ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!user) ...[
            Container(width: 31, height: 31, decoration: BoxDecoration(color: const Color(0xFF29365E), borderRadius: BorderRadius.circular(10)), child: Icon(Icons.all_inclusive, size: 18, color: _accent)),
            const SizedBox(width: 11),
          ],
          Flexible(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 650),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: user ? const Color(0xFF26345B) : _surface,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: user ? const Color(0xFF3B4D7B) : _line),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (message.text.isNotEmpty)
                  SelectableText(message.text, style: const TextStyle(fontSize: 13, height: 1.55, color: Color(0xFFE0E5F0))),
                if (message.attachments.isNotEmpty) ...[
                  if (message.text.isNotEmpty) const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: message.attachments.map((attachment) => Container(
                      constraints: const BoxConstraints(maxWidth: 260),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: user ? const Color(0xFF1D2B4C) : _surface2,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _line),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(_fileIcon(attachment.name), size: 19, color: _accent),
                        const SizedBox(width: 8),
                        Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(attachment.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                          Text(_formatFileSize(attachment.size), style: const TextStyle(fontSize: 9, color: _muted)),
                        ])),
                      ]),
                    )).toList(),
                  ),
                ],
                const SizedBox(height: 5),
                Align(alignment: Alignment.centerRight, child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: message.text));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Message copié.')));
                  },
                  child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.copy_rounded, size: 13, color: _muted)),
                )),
              ]),
            ),
          ),
          if (user) ...[
            const SizedBox(width: 11),
            const CircleAvatar(radius: 15, backgroundColor: Color(0xFF293654), child: Icon(Icons.person_outline, size: 17)),
          ],
        ],
      ),
    );
  }
}

class _ThinkingIndicator extends StatefulWidget {
  const _ThinkingIndicator();

  @override
  State<_ThinkingIndicator> createState() => _ThinkingIndicatorState();
}

class _ThinkingIndicatorState extends State<_ThinkingIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _animation;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Row(children: [
      Container(width: 31, height: 31, decoration: BoxDecoration(color: const Color(0xFF29365E), borderRadius: BorderRadius.circular(10)), child: Icon(Icons.all_inclusive, size: 18, color: _accent)),
      const SizedBox(width: 12),
      AnimatedBuilder(animation: _animation, builder: (context, _) => Row(children: List.generate(3, (i) => Container(
        margin: const EdgeInsets.only(right: 5),
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: _accent.withOpacity(.3 + ((_animation.value + i * .18) % 1) * .7), shape: BoxShape.circle),
      )))),
      const SizedBox(width: 7),
      const Text('NEXA prépare une réponse de démonstration...', style: TextStyle(color: _muted, fontSize: 11)),
    ]),
  );
}