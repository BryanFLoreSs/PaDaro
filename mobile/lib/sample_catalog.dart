import 'package:flutter/material.dart' show DateTimeRange;

class SampleTool {
  const SampleTool({
    required this.name,
    required this.owner,
    required this.description,
    required this.category,
    this.image,
    this.owned = false,
    this.listingIndex,
    this.blockedDates = const [],
    this.rate = 100,
  });

  final String name;
  final String owner;
  final String description;
  final String category;
  final String? image;
  final bool owned;
  final int? listingIndex;
  final List<DateTimeRange> blockedDates;
  final int rate;

  bool get rents => rate > 0;
  String get offer => 'Rent · ₱$rate/day';
}

const catalog = [
  SampleTool(
    name: 'DeWalt 18V Cordless Drill',
    category: 'Power tools',
    owner: 'Marco Cruz',
    description: 'Cordless drill and driver kit with two batteries, a charger, and bits for home repairs.',
    image: 'assets/equipment/drill.jpg',
    rate: 150,
  ),
  SampleTool(
    name: 'Stihl Grass Cutter',
    category: 'Garden equipment',
    owner: 'Ernesto Tan',
    description: 'Grass cutter with shoulder harness for yard maintenance.',
    image: 'assets/equipment/cutter.jpg',
    rate: 300,
  ),
  SampleTool(
    name: 'Aluminum Extension Ladder',
    category: 'Ladders',
    owner: 'PaDaro Equipment Hub',
    description: 'A 12-foot extension ladder for reaching higher work areas.',
    image: 'assets/equipment/ladder.jpg',
    rate: 150,
  ),
  SampleTool(
    name: 'Steel Wheelbarrow',
    category: 'Garden equipment',
    owner: 'Aling Precy',
    description: 'A steel wheelbarrow for moving soil and garden supplies.',
    image: 'assets/equipment/wheelbarrow.jpg',
    rate: 100,
  ),
];
