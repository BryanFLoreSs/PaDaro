import 'package:flutter/material.dart' show DateTimeRange;

import 'pickup_map.dart';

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
    this.coordinates,
    this.pickupLocation,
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
  final PickupCoordinates? coordinates;
  final String? pickupLocation;

  bool get rents => rate > 0;
  String get offer => 'Rent · ₱$rate/day';
}

const catalog = [
  SampleTool(
    name: 'Kubota L4018 4WD Tractor + Rotary Tiller',
    category: 'Farm machinery',
    owner: 'Engr. Danilo Reyes',
    description: '40 HP 4WD diesel tractor with a 1.6m rear rotary tiller for Bukidnon upland corn plots and rice paddies.',
    image: 'assets/equipment/kubota_tractor.jpg',
    rate: 3500,
    coordinates: PickupCoordinates(lat: 8.1568, lng: 125.1255),
    pickupLocation: 'Brgy. Sumpong, Malaybalay City',
  ),
  SampleTool(
    name: 'Kubota DC-70 Plus Combine Harvester',
    category: 'Farm machinery',
    owner: 'Bukidnon Harvest Co-op',
    description: 'High-capacity rice combine harvester with rubber crawler tracks for fast, low-loss palay harvesting.',
    image: 'assets/equipment/combine_harvester.jpg',
    rate: 6500,
    coordinates: PickupCoordinates(lat: 7.9112, lng: 125.0914),
    pickupLocation: 'Poblacion, Valencia City',
  ),
  SampleTool(
    name: 'Kuliglig Hand Tractor with Trailer',
    category: 'Farm machinery',
    owner: 'Ernesto Tan',
    description: 'Heavy-duty walk-behind diesel hand tractor with cage wheels and steel cargo trailer for farm-to-road hauling.',
    image: 'assets/equipment/hand_tractor.jpg',
    rate: 1200,
    coordinates: PickupCoordinates(lat: 8.1449, lng: 125.1346),
    pickupLocation: 'Brgy. Casisang, Malaybalay City',
  ),
  SampleTool(
    name: 'Komatsu PC55 Mini Excavator (Backhoe)',
    category: 'Heavy equipment',
    owner: 'Malaybalay Earthworks',
    description: 'Compact 5-ton rubber-track mini excavator for drainage trenching, farm road grading, and site clearing.',
    image: 'assets/equipment/mini_excavator.jpg',
    rate: 8500,
    coordinates: PickupCoordinates(lat: 8.1632, lng: 125.1189),
    pickupLocation: 'Brgy. Kalasungay, Malaybalay City',
  ),
  SampleTool(
    name: 'Isuzu Elf 6-Wheeler Cargo Dump Truck',
    category: 'Vehicles & hauling',
    owner: 'Marco Cruz Hauling',
    description: '6-wheeler light dump truck for hauling harvested corn, palay sacks, gravel, and farm supplies.',
    image: 'assets/equipment/dump_truck.jpg',
    rate: 4500,
    coordinates: PickupCoordinates(lat: 8.3665, lng: 124.8658),
    pickupLocation: 'Tankulan, Manolo Fortich',
  ),
  SampleTool(
    name: '10 kVA Silent Diesel Generator',
    category: 'Generators & pumps',
    owner: 'PaDaro Equipment Hub',
    description: 'Sound-attenuated 10 kVA diesel generator for rice mills, poultry houses, welding, and field backup power.',
    image: 'assets/equipment/diesel_generator.jpg',
    rate: 1800,
    coordinates: PickupCoordinates(lat: 8.1524, lng: 125.1288),
    pickupLocation: 'Fortich St., Malaybalay City',
  ),
  SampleTool(
    name: 'Honda 3-Inch Irrigation Water Pump',
    category: 'Generators & pumps',
    owner: 'Lito Villanueva',
    description: 'High-flow 3-inch gasoline water pump with suction hose and strainer for paddy irrigation and flood draining.',
    image: 'assets/equipment/water_pump.jpg',
    rate: 650,
    coordinates: PickupCoordinates(lat: 7.7654, lng: 125.0041),
    pickupLocation: 'North Poblacion, Maramag',
  ),
  SampleTool(
    name: '1-Bagger Concrete Mixer (Diesel)',
    category: 'Construction equipment',
    owner: 'Casisang Builders Supply',
    description: 'Towable 1-bagger diesel concrete mixer for farm-to-market pathways, solar dryers, and bodega slabs.',
    image: 'assets/equipment/concrete_mixer.jpg',
    rate: 1100,
    coordinates: PickupCoordinates(lat: 8.1396, lng: 125.1319),
    pickupLocation: 'Purok 4, Brgy. Casisang, Malaybalay',
  ),
  SampleTool(
    name: '300A Heavy-Duty Inverter Welding Machine',
    category: 'Construction equipment',
    owner: 'Jun-Jun Metalworks',
    description: '300A inverter arc welder with heavy-duty electrode holder and ground clamp for gate, trailer, and implement repairs.',
    image: 'assets/equipment/welding_machine.jpg',
    rate: 550,
    coordinates: PickupCoordinates(lat: 8.1592, lng: 125.1322),
    pickupLocation: 'Brgy. 9, Malaybalay City',
  ),
  SampleTool(
    name: 'Knapsack Power Mist Blower & Sprayer',
    category: 'Other equipment',
    owner: 'Aling Precy Agro Supply',
    description: 'Gasoline backpack power mist blower for fast, uniform foliar spraying across corn, vegetable, and orchard rows.',
    image: 'assets/equipment/power_sprayer.jpg',
    rate: 450,
    coordinates: PickupCoordinates(lat: 7.9022, lng: 125.0987),
    pickupLocation: 'Sayre Hwy, Valencia City',
  ),
];
