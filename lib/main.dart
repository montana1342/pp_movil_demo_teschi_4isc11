import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AppMovilDemo());
}

class AppMovilDemo extends StatelessWidget {
  const AppMovilDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'App Movil Demo - TESCHI',
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
      ),
      home: const PracticaLocalPage(),
    );
  }
}

class PracticaLocalPage extends StatefulWidget {
  const PracticaLocalPage({super.key});

  @override
  State<PracticaLocalPage> createState() => _PracticaLocalPageState();
}

class _PracticaLocalPageState extends State<PracticaLocalPage> {
  final TextEditingController _controller = TextEditingController();
  Database? _db;
  List<dynamic> _registros = [];
  String _estadoRed = 'Verificando...';
  String _respuestaHttp = 'Sin consulta HTTP aun.';
  bool _cargandoHttp = false;
  String _estadoBle = 'No consultado';
  bool _escaneandoBle = false;

  @override
  void initState() {
    super.initState();
    _initTodo();
  }

  Future<void> _initTodo() async {
    await _initDb();
    await _checarRed();
    await _cargarRegistros();
    await _checarBle();
  }

  Future<void> _initDb() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, 'teschi_demo.db');
    _db = await openDatabase(
      fullPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE registros (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            texto TEXT NOT NULL,
            creado TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<void> _checarRed() async {
    final resultado = await Connectivity().checkConnectivity();
    final sinRed =
        resultado.isEmpty || resultado.contains(ConnectivityResult.none);
    setState(() {
      _estadoRed = sinRed
          ? 'Sin red'
          : 'Conectado (${resultado.map((e) => e.name).join(', ')})';
    });
  }

  Future<void> _cargarRegistros() async {
    if (_db == null) return;
    final data = await _db!.query('registros', orderBy: 'id DESC');
    setState(() {
      _registros = data;
    });
  }

  Future<void> _agregarRegistro() async {
    final texto = _controller.text.trim();
    if (texto.isEmpty || _db == null) return;

    await _db!.insert('registros', {
      'texto': texto,
      'creado': DateTime.now().toIso8601String().substring(0, 19),
    });
    _controller.clear();
    await _cargarRegistros();
  }

  Future<void> _eliminarRegistro(int id) async {
    if (_db == null) return;
    await _db!.delete('registros', where: 'id = ?', whereArgs: [id]);
    await _cargarRegistros();
  }

  Future<void> _consultarHttp() async {
    setState(() {
      _cargandoHttp = true;
      _respuestaHttp = 'Consultando API...';
    });
    try {
      final uri = Uri.parse('https://jsonplaceholder.typicode.com/todos/1');
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final jsonMap = jsonDecode(res.body) as Map<dynamic, dynamic>;
        setState(() {
          _respuestaHttp =
              'HTTP 200 · ID ${jsonMap['id']}: ${jsonMap['title']}';
        });
      } else {
        setState(() {
          _respuestaHttp = 'HTTP ${res.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _respuestaHttp = 'Error HTTP: $e';
      });
    } finally {
      setState(() {
        _cargandoHttp = false;
      });
    }
  }

  Future<void> _checarBle() async {
    try {
      final soportado = await FlutterBluePlus.isSupported;
      if (!soportado) {
        setState(() {
          _estadoBle = 'BLE no soportado en este emulador';
        });
        return;
      }
      final state = await FlutterBluePlus.adapterState.first;
      setState(() {
        _estadoBle = 'Adaptador BLE: ${state.name}';
      });
    } catch (e) {
      setState(() {
        _estadoBle = 'BLE en emulador: $e';
      });
    }
  }

  Future<void> _toggleEscaneoBle() async {
    try {
      if (_escaneandoBle) {
        await FlutterBluePlus.stopScan();
        setState(() {
          _escaneandoBle = false;
          _estadoBle = 'Escaneo BLE detenido';
        });
      } else {
        setState(() {
          _escaneandoBle = true;
          _estadoBle = 'Escaneando BLE (3s)...';
        });
        await FlutterBluePlus.startScan(timeout: const Duration(seconds: 3));
        await Future.delayed(const Duration(seconds: 3));
        setState(() {
          _escaneandoBle = false;
          _estadoBle = 'Escaneo BLE finalizado';
        });
      }
    } catch (e) {
      setState(() {
        _escaneandoBle = false;
        _estadoBle = 'BLE sin hardware real: $e';
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _db?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('TESCHI · 4ISC11 Demo'),
        actions: [
          IconButton(
            onPressed: () async {
              await _checarRed();
              await _checarBle();
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar red y BLE',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Estado de red: $_estadoRed'),
                  const SizedBox(height: 4),
                  Text('Bluetooth: $_estadoBle'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _cargandoHttp ? null : _consultarHttp,
                    child: Text(_cargandoHttp ? 'Cargando...' : 'Probar HTTP'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _toggleEscaneoBle,
                    child: Text(_escaneandoBle ? 'Detener BLE' : 'Escanear BLE'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _respuestaHttp,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      labelText: 'Nuevo registro SQLite',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _agregarRegistro(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _agregarRegistro,
                  child: const Text('Guardar'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _registros.isEmpty
                  ? const Center(child: Text('Sin registros guardados aun.'))
                  : ListView.builder(
                      itemCount: _registros.length,
                      itemBuilder: (context, index) {
                        final item = _registros[index];
                        return Card(
                          child: ListTile(
                            title: Text(item['texto'].toString()),
                            subtitle:
                                Text('ID ${item['id']} · ${item['creado']}'),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () =>
                                  _eliminarRegistro(item['id'] as int),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}