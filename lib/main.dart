import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

void main() {
  runApp(const WeightTrackerApp());
}

class WeightTrackerApp extends StatelessWidget {
  const WeightTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vazn Kuzatuvchi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        cardTheme: const CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
        ),
      ),
      home: const WeightHomePage(),
    );
  }
}

class WeightEntry {
  final DateTime date;
  final double weight;

  WeightEntry(this.date, this.weight);

  Map<String, dynamic> toMap() => {
    'date': date.toIso8601String(),
    'weight': weight,
  };

  factory WeightEntry.fromMap(Map<String, dynamic> map) {
    return WeightEntry(
      DateTime.parse(map['date'] as String),
      (map['weight'] as num).toDouble(),
    );
  }
}

class WeightHomePage extends StatefulWidget {
  const WeightHomePage({super.key});

  @override
  State<WeightHomePage> createState() => _WeightHomePageState();
}

class _WeightHomePageState extends State<WeightHomePage> {
  List<WeightEntry> entries = [];
  double? height;
  double? targetWeight;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final jsonList = prefs.getStringList('weight_entries') ?? [];
      entries = jsonList
          .map((jsonStr) => WeightEntry.fromMap(jsonDecode(jsonStr)))
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));

      setState(() {
        height = prefs.getDouble('height');
        targetWeight = prefs.getDouble('target_weight');
        isLoading = false;
      });
    } catch (e) {
      debugPrint('Load error: $e');
      setState(() => isLoading = false);
    }
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = entries.map((e) => jsonEncode(e.toMap())).toList();

    await Future.wait([
      prefs.setStringList('weight_entries', jsonList),
      if (height != null) prefs.setDouble('height', height!),
      if (targetWeight != null) prefs.setDouble('target_weight', targetWeight!),
    ]);
  }

  double? get bmi {
    if (height == null || entries.isEmpty) return null;
    final weight = entries.last.weight;
    return weight / (height! * height!);
  }

  String get bmiCategory {
    final b = bmi;
    if (b == null) return "—";
    if (b < 18.5) return "Kam vazn";
    if (b < 25) return "Normal";
    if (b < 30) return "Ortiqcha vazn";
    return "Semizlik";
  }

  Color get bmiColor {
    final b = bmi;
    if (b == null) return Colors.grey;
    if (b < 18.5) return Colors.blue;
    if (b < 25) return Colors.green;
    if (b < 30) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final currentWeight = entries.isNotEmpty ? entries.last.weight : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vazn Kuzatuvchi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _showSettings,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader(currentWeight)),
            if (entries.length >= 2)
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 260,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: _buildChart(),
                  ),
                ),
              ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                    (context, index) {
                  final entry = entries[entries.length - 1 - index];
                  final prev = index + 1 < entries.length
                      ? entries[entries.length - 1 - (index + 1)].weight
                      : null;

                  final diff = prev != null ? entry.weight - prev : null;

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.teal.withOpacity(0.15),
                      child: Text('${index + 1}'),
                    ),
                    title: Text('${entry.weight.toStringAsFixed(1)} kg'),
                    subtitle: Text(DateFormat('yyyy-MM-dd • EEEE').format(entry.date)),
                    trailing: diff != null
                        ? Text(
                      diff > 0
                          ? '+${diff.toStringAsFixed(1)}'
                          : diff.toStringAsFixed(1),
                      style: TextStyle(
                        color: diff > 0 ? Colors.red : Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                        : null,
                  );
                },
                childCount: entries.length,
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 90)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addWeight,
        label: const Text('Vazn kiritish'),
        icon: const Icon(Icons.add),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildHeader(double? currentWeight) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hozirgi vazn',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                currentWeight != null ? '${currentWeight.toStringAsFixed(1)} kg' : '—',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              if (bmi != null) ...[
                Row(
                  children: [
                    Text(
                      'BMI: ${bmi!.toStringAsFixed(1)}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: bmiColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        bmiCategory,
                        style: TextStyle(color: bmiColor, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
              if (targetWeight != null && currentWeight != null) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.flag, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Maqsadgacha: ${(targetWeight! - currentWeight).toStringAsFixed(1)} kg',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChart() {
    final spots = entries
        .asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), e.value.weight))
        .toList();

    return LineChart(
      LineChartData(
        gridData: FlGridData(show: true),
        titlesData: FlTitlesData(
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: (entries.length / 6).ceilToDouble().clamp(1, double.infinity),
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i < 0 || i >= entries.length) return const Text('');
                return Text(
                  DateFormat('d.M').format(entries[i].date),
                  style: const TextStyle(fontSize: 10),
                );
              },
            ),
          ),
          leftTitles: const AxisTitles(
            axisNameWidget: Padding(
              padding: EdgeInsets.only(right: 8),
              child: Text('kg'),
            ),
            sideTitles: SideTitles(showTitles: true, reservedSize: 40),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: Colors.teal,
            barWidth: 3,
            dotData: FlDotData(show: true),
          ),
          if (targetWeight != null)
            LineChartBarData(
              spots: spots.map((s) => FlSpot(s.x, targetWeight!)).toList(),
              isCurved: false,
              color: Colors.teal.withOpacity(0.4),
              barWidth: 2,
              dotData: const FlDotData(show: false),
              dashArray: [5, 5],
            ),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (touchedSpots) => Colors.teal,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final date = entries[spot.x.toInt()].date;
                return LineTooltipItem(
                  '${DateFormat('dd.MM.yy').format(date)}\n${spot.y.toStringAsFixed(1)} kg',
                  const TextStyle(color: Colors.white, fontSize: 14),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }

  void _addWeight() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yangi vazn'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Vazn (kg)',
            hintText: 'masalan: 72.5',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Bekor'),
          ),
          TextButton(
            onPressed: () {
              final w = double.tryParse(ctrl.text.replaceAll(',', '.'));
              if (w != null && w > 20 && w < 300) {
                setState(() {
                  entries.add(WeightEntry(DateTime.now(), w));
                });
                _saveData();
              }
              Navigator.pop(context);
            },
            child: const Text('Saqlash'),
          ),
        ],
      ),
    );
  }

  void _showSettings() {
    final hCtrl = TextEditingController(text: height?.toStringAsFixed(2));
    final tCtrl = TextEditingController(text: targetWeight?.toStringAsFixed(1));

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sozlamalar'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: hCtrl,
              decoration: const InputDecoration(labelText: 'Bo‘y (m)'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: tCtrl,
              decoration: const InputDecoration(labelText: 'Maqsad vazn (kg)'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Bekor'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                height = double.tryParse(hCtrl.text.replaceAll(',', '.'));
                targetWeight = double.tryParse(tCtrl.text.replaceAll(',', '.'));
              });
              _saveData();
              Navigator.pop(context);
            },
            child: const Text('Saqlash'),
          ),
        ],
      ),
    );
  }
}