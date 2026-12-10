import 'package:flutter/material.dart';

enum Kind {
  material('Material', 'Materials', Icons.inventory_2_rounded),
  labour('Labour', 'Labour', Icons.engineering_rounded),
  other('Other', 'Other expenses', Icons.receipt_long_rounded);

  const Kind(this.label, this.plural, this.icon);
  final String label, plural;
  final IconData icon;
}

class Category {
  const Category(this.name, this.icon, {this.unit = 'Piece'});
  final String name;
  final IconData icon;
  final String unit;
}

const materialCategories = [
  Category('Cement', Icons.shopping_bag_rounded, unit: 'Bag'),
  Category('Sand (Ret)', Icons.terrain_rounded, unit: 'Truck'),
  Category('Bricks (Eent)', Icons.view_module_rounded, unit: 'Piece'),
  Category('Steel (Sariya)', Icons.view_week_rounded, unit: 'KG'),
  Category('Gravel (Bajri)', Icons.landscape_rounded, unit: 'Truck'),
  Category('Tiles', Icons.grid_view_rounded, unit: 'Box'),
  Category('Paint', Icons.format_paint_rounded, unit: 'Litre'),
  Category('Electrical Material', Icons.electrical_services_rounded),
  Category('Plumbing Material', Icons.plumbing_rounded),
  Category('Other Materials', Icons.category_rounded),
];

const labourCategories = [
  Category('Mason (Mistri)', Icons.construction_rounded),
  Category('Labour (Mazdoor)', Icons.person_rounded),
  Category('Carpenter', Icons.carpenter_rounded),
  Category('Electrician', Icons.bolt_rounded),
  Category('Plumber', Icons.plumbing_rounded),
  Category('Painter', Icons.format_paint_rounded),
  Category('Contractor', Icons.badge_rounded),
  Category('Other Workers', Icons.groups_rounded),
];

const otherCategories = [
  Category('JCB Machine', Icons.agriculture_rounded),
  Category('Tractor', Icons.agriculture_rounded),
  Category('Water Tanker', Icons.water_drop_rounded),
  Category('Electricity', Icons.bolt_rounded),
  Category('Transportation', Icons.local_shipping_rounded),
  Category('Architect Fees', Icons.architecture_rounded),
  Category('Contractor Fees', Icons.badge_rounded),
  Category('Government Charges', Icons.account_balance_rounded),
  Category('Miscellaneous', Icons.more_horiz_rounded),
];

const units = [
  'Bag', 'KG', 'Quintal', 'Ton', 'CFT', 'Brass', 'Piece', 'Truck', 'Trolley', //
  'Box', 'Bundle', 'Litre', 'Sq ft', 'Metre', 'Set',
];

List<Category> categoriesOf(Kind k) => switch (k) {
  Kind.material => materialCategories,
  Kind.labour => labourCategories,
  Kind.other => otherCategories,
};

IconData iconFor(Kind k, String category) =>
    categoriesOf(k).where((c) => c.name == category).firstOrNull?.icon ?? k.icon;
