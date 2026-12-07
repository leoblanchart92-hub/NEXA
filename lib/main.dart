import 'package:flutter/material.dart';

void main() {
  runApp(const NexaApp());
}

const Color _background = Color(0xFF080B12);
const Color _panel = Color(0xFF101621);
const Color _panelLight = Color(0xFF151E2B);
const Color _accent = Color(0xFF7C8CFF);
const Color _muted = Color(0xFF8792A6);

class NexaApp extends StatelessWidget {
  const NexaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NEXA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        fontFamily: 'Segoe UI',
        colorScheme: const ColorScheme.dark(
          primary: _accent,
          surface: _panel,
        ),
        useMaterial3: true,
      ),
      home: const NexaHomePage(),
    );
  }
}

class NexaHomePage extends StatefulWidget {
  const NexaHomePage({super.key});

  @override
  State<NexaHomePage> createState() => _NexaHomePageState();
}

class _NexaHomePageState extends State<NexaHomePage> {
  final TextEditingController _messageController = TextEditingController();
  int _selectedPage = 0;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          _buildSidebar(),
          Expanded(
            child: Column(
              children: [
                _buildTopBar(),
                Expanded(
                  child: _selectedPage == 0
                      ? _buildAssistantPage()
                      : _buildPlaceholderPage(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 248,
      decoration: const BoxDecoration(
        color: Color(0xFF0C111A),
        border: Border(right: BorderSide(color: Color(0xFF1B2533))),
      ),
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF9AA5FF), Color(0xFF5968D9)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.auto_awesome, color: Colors.white),
              ),
              const SizedBox(width: 11),
              const Text(
                'NEXA',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 42),
          const _SectionLabel('ESPACE DE TRAVAIL'),
          const SizedBox(height: 12),
          _navItem(Icons.chat_bubble_outline, 'Assistant', 0),
          _navItem(Icons.history, 'Historique', 1),
          _navItem(Icons.folder_outlined, 'Fichiers', 2),
          const SizedBox(height: 30),
          const _SectionLabel('PERSONNALISATION'),
          const SizedBox(height: 12),
          _navItem(Icons.tune, 'Paramètres', 3),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF202B3A)),
            ),
            child: const Row(
              children: [
                Icon(Icons.circle, size: 9, color: Color(0xFF54D6A0)),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Interface initiale',
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                ),
                Text('v0.1', style: TextStyle(color: _muted, fontSize: 11)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: Color(0xFF29344B),
                child: Icon(Icons.person, size: 18, color: Colors.white70),
              ),
              SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mon espace', style: TextStyle(fontSize: 12)),
                  Text('Utilisateur', style: TextStyle(color: _muted, fontSize: 11)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, String label, int index) {
    final selected = _selectedPage == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _selectedPage = index),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF20294A) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: selected ? _accent : _muted),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : _muted,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 30),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFF1B2533))),
      ),
      child: Row(
        children: [
          Text(
            _selectedPage == 0 ? 'Assistant' : _pageTitle(),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF253044)),
            ),
            child: const Row(
              children: [
                Icon(Icons.circle, size: 7, color: Color(0xFF54D6A0)),
                SizedBox(width: 8),
                Text('Système prêt', style: TextStyle(fontSize: 11, color: _muted)),
              ],
            ),
          ),
          const SizedBox(width: 15),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () {},
            icon: const Icon(Icons.notifications_none, color: _muted),
          ),
        ],
      ),
    );
  }

  String _pageTitle() {
    switch (_selectedPage) {
      case 1:
        return 'Historique';
      case 2:
        return 'Fichiers';
      case 3:
        return 'Paramètres';
      default:
        return 'Assistant';
    }
  }

  Widget _buildAssistantPage() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 34),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 850),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 35),
                  Center(
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF20294A),
                        boxShadow: [
                          BoxShadow(
                            color: _accent.withValues(alpha: 0.18),
                            blurRadius: 45,
                            spreadRadius: 8,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.auto_awesome, size: 34, color: _accent),
                    ),
                  ),
                  const SizedBox(height: 27),
                  const Text(
                    'Bonjour, bienvenue sur NEXA.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 29, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Votre espace personnel. Que souhaitez-vous faire aujourd’hui ?',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, fontSize: 14),
                  ),
                  const SizedBox(height: 42),
                  const Text(
                    'POUR COMMENCER',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 10,
                      letterSpacing: 1.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: const [
                      _SuggestionCard(
                        icon: Icons.lightbulb_outline,
                        title: 'Trouver une idée',
                        subtitle: 'Réfléchir à un nouveau projet',
                      ),
                      _SuggestionCard(
                        icon: Icons.code,
                        title: 'M’aider à coder',
                        subtitle: 'Comprendre ou créer du code',
                      ),
                      _SuggestionCard(
                        icon: Icons.edit_note,
                        title: 'Écrire un texte',
                        subtitle: 'Rédiger, corriger ou reformuler',
                      ),
                    ],
                  ),
                  const SizedBox(height: 35),
                  Container(
                    padding: const EdgeInsets.fromLTRB(17, 12, 10, 10),
                    decoration: BoxDecoration(
                      color: _panel,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: const Color(0xFF2A3548)),
                    ),
                    child: Column(
                      children: [
                        TextField(
                          controller: _messageController,
                          minLines: 2,
                          maxLines: 5,
                          decoration: const InputDecoration(
                            hintText: 'Écrivez votre message à NEXA...',
                            hintStyle: TextStyle(color: Color(0xFF657187)),
                            border: InputBorder.none,
                          ),
                          onSubmitted: (_) => _showDraftNotice(),
                        ),
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'Ajouter un fichier (bientôt)',
                              onPressed: () {},
                              icon: const Icon(Icons.add, color: _muted),
                            ),
                            const Text(
                              'IA non connectée pour le moment',
                              style: TextStyle(color: _muted, fontSize: 11),
                            ),
                            const Spacer(),
                            FilledButton.icon(
                              onPressed: _showDraftNotice,
                              style: FilledButton.styleFrom(
                                backgroundColor: _accent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 17,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                              icon: const Icon(Icons.arrow_upward, size: 16),
                              label: const Text('Envoyer'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'NEXA est en construction. La connexion à l’intelligence artificielle arrivera dans une prochaine étape.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF657187), fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlaceholderPage() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _selectedPage == 1
                ? Icons.history
                : _selectedPage == 2
                    ? Icons.folder_outlined
                    : Icons.settings_outlined,
            size: 42,
            color: _accent,
          ),
          const SizedBox(height: 16),
          Text(
            _pageTitle(),
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Cette section sera développée prochainement.',
            style: TextStyle(color: _muted),
          ),
        ],
      ),
    );
  }

  void _showDraftNotice() {
    if (_messageController.text.trim().isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('L’assistant IA sera connecté dans une prochaine étape.'),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: Color(0xFF647087),
        fontSize: 9,
        letterSpacing: 1.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF202B3A)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFF20294A),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: _accent, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: _muted, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
