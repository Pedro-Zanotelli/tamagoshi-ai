// lib/main.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ChangeNotifierProvider(
      create: (_) => PetState(prefs),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tamagotchi AI',
      theme: ThemeData(
        primarySwatch: Colors.indigo,
      ),
      home: const HomePage(),
    );
  }
}

class PetState extends ChangeNotifier {
  final SharedPreferences prefs;

  int hunger = 50; // 0..100 (0 full, 100 starving)
  int happiness = 70; // 0..100
  int energy = 80; // 0..100
  String petName = 'Pip';
  List<String> memories = [];

  PetState(this.prefs) {
    _load();
  }

  void _load() {
    hunger = prefs.getInt('hunger') ?? hunger;
    happiness = prefs.getInt('happiness') ?? happiness;
    energy = prefs.getInt('energy') ?? energy;
    petName = prefs.getString('petName') ?? petName;
    memories = prefs.getStringList('memories') ?? memories;
    notifyListeners();
  }

  void _save() {
    prefs.setInt('hunger', hunger);
    prefs.setInt('happiness', happiness);
    prefs.setInt('energy', energy);
    prefs.setString('petName', petName);
    prefs.setStringList('memories', memories);
  }

  void feed() {
    hunger = (hunger - 20).clamp(0, 100);
    happiness = (happiness + 8).clamp(0, 100);
    _save();
    notifyListeners();
  }

  void play() {
    happiness = (happiness + 15).clamp(0, 100);
    energy = (energy - 15).clamp(0, 100);
    hunger = (hunger + 8).clamp(0, 100);
    _save();
    notifyListeners();
  }

  void pet() {
    happiness = (happiness + 10).clamp(0, 100);
    _save();
    notifyListeners();
  }

  void rest() {
    energy = (energy + 25).clamp(0, 100);
    hunger = (hunger + 5).clamp(0, 100);
    _save();
    notifyListeners();
  }

  void addMemory(String text) {
    memories.add(text);
    if (memories.length > 100) memories.removeAt(0);
    _save();
    notifyListeners();
  }
}

class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _chatController = TextEditingController();
  bool _loadingAI = false;
  String _lastAIMessage = '';

  // IMPORTANT: keep API keys out of source control. Use secure storage or server-side proxy.
  static const String openaiApiProxy = 'http://10.0.2.2:3000/v1/chat';
  // On Android emulator use 10.0.2.2 to reach localhost backend. Adjust for real backend URL.

  @override
  Widget build(BuildContext context) {
    final pet = Provider.of<PetState>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tamagotchi AI'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () => _showAbout(context),
          )
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),
            _petCard(pet),
            const SizedBox(height: 12),
            _statusRow(pet),
            const SizedBox(height: 12),
            _actionButtons(pet),
            const Divider(),
            _aiChatSection(pet),
          ],
        ),
      ),
    );
  }

  Widget _petCard(PetState pet) {
    final mood = _petMood(pet);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Row(
          children: [
            // Simple circular avatar representing the pet
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: Colors.indigo.shade100,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  pet.petName[0].toUpperCase(),
                  style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(pet.petName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('Mood: $mood'),
                  const SizedBox(height: 6),
                  Text(_lastAIMessage.isEmpty ? 'Diga algo para conversar com ele!' : 'Última resposta: $_lastAIMessage'),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  String _petMood(PetState pet) {
    final score = (pet.happiness + (100 - pet.hunger) + pet.energy) / 3;
    if (score > 75) return 'Feliz';
    if (score > 50) return 'Ok';
    if (score > 30) return 'Triste';
    return 'Necessitado';
  }

  Widget _statusRow(PetState pet) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _statusBar('Fome', pet.hunger, Colors.red),
          _statusBar('Felicidade', pet.happiness, Colors.amber),
          _statusBar('Energia', pet.energy, Colors.green),
        ],
      ),
    );
  }

  Widget _statusBar(String label, int value, Color color) {
    return Column(
      children: [
        Text(label),
        const SizedBox(height: 6),
        SizedBox(
          width: 100,
          child: LinearProgressIndicator(value: value / 100.0, minHeight: 10),
        ),
        const SizedBox(height: 6),
        Text('$value'),
      ],
    );
  }

  Widget _actionButtons(PetState pet) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          ElevatedButton.icon(
            onPressed: () {
              pet.feed();
              _showSnack('Você alimentou ${pet.petName}!');
            },
            icon: const Icon(Icons.restaurant),
            label: const Text('Alimentar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              pet.play();
              _showSnack('Vocês brincaram juntos!');
            },
            icon: const Icon(Icons.videogame_asset),
            label: const Text('Brincar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              pet.pet();
              _showSnack('Você acariciou o pet ❤');
            },
            icon: const Icon(Icons.pets),
            label: const Text('Acariciar'),
          ),
        ],
      ),
    );
  }

  Widget _aiChatSection(PetState pet) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Converse com seu pet', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _chatController,
                    decoration: const InputDecoration(hintText: 'Diga algo...'),
                  ),
                ),
                const SizedBox(width: 8),
                _loadingAI
                    ? const CircularProgressIndicator()
                    : ElevatedButton(
                        onPressed: () => _sendToAI(pet),
                        child: const Text('Enviar'),
                      ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: pet.memories.reversed.map((m) => Card(child: Padding(padding: const EdgeInsets.all(8.0), child: Text(m)))).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _sendToAI(PetState pet) async {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;

    setState(() => _loadingAI = true);
    try {
      final prompt = '''Você é um pet virtual chamado ${pet.petName}. Responda de forma curta e afetuosa (1-2 frases). Use o nome do dono se souber. Mencione se o pet está feliz ou com fome, por exemplo.'
Usuário: $text
Pet:''';

      final aiResp = await _callProxy(prompt);
      setState(() {
        _lastAIMessage = aiResp;
      });

      pet.addMemory('Você: $text');
      pet.addMemory('${pet.petName}: $aiResp');

      if (aiResp.toLowerCase().contains('com fome') || aiResp.toLowerCase().contains('fome')) {
        pet.hunger = (pet.hunger + 5).clamp(0, 100);
      } else {
        pet.happiness = (pet.happiness + 4).clamp(0, 100);
      }

    } catch (e) {
      _showSnack('Erro ao conversar com IA: \$e');
    } finally {
      _chatController.clear();
      setState(() => _loadingAI = false);
    }
  }

  Future<String> _callProxy(String prompt) async {
    final uri = Uri.parse(openaiApiProxy);
    final response = await http.post(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode({'prompt': prompt}));
    if (response.statusCode != 200) {
      throw Exception('Proxy error: \${response.statusCode}');
    }
    final map = jsonDecode(response.body);
    return map['response'] ?? '';
  }

  void _showAbout(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sobre'),
        content: const Text('Tamagotchi AI — starter. Configure o backend, substitua chaves e polia!'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))
        ],
      ),
    );
  }
}