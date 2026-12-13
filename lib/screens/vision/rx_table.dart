import 'package:material_ui/material_ui.dart';

import '../../models/vision_prescription.dart';

/// Read-only table of a prescription's values: rows are fields, columns are
/// right eye (OD) and left eye (OS).
class RxTable extends StatelessWidget {
  const RxTable({super.key, required this.rx});
  final VisionPrescription rx;

  @override
  Widget build(BuildContext context) {
    final head = Theme.of(context).textTheme.labelLarge;
    TableRow row(String label, String r, String l, {bool header = false}) =>
        TableRow(
          children: [
            for (final (i, t) in [label, r, l].indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Text(
                  t,
                  style: header || i == 0 ? head : null,
                  textAlign: i == 0 ? TextAlign.start : TextAlign.end,
                ),
              ),
          ],
        );
    final hasPrism = rx.right.prism != null || rx.left.prism != null;
    final hasAdd = rx.right.add != null || rx.left.add != null;
    return Table(
      columnWidths: const {0: FlexColumnWidth(1.2)},
      border: TableBorder(
        horizontalInside: BorderSide(
          color: Theme.of(context).dividerColor,
          width: 0.5,
        ),
      ),
      children: [
        row('', 'Right (OD)', 'Left (OS)', header: true),
        row(
          'Sphere',
          Rx.diopters(rx.right.sphere),
          Rx.diopters(rx.left.sphere),
        ),
        row(
          'Cylinder',
          Rx.diopters(rx.right.cylinder),
          Rx.diopters(rx.left.cylinder),
        ),
        row('Axis', Rx.axis(rx.right.axis), Rx.axis(rx.left.axis)),
        if (hasAdd)
          row('Add', Rx.diopters(rx.right.add), Rx.diopters(rx.left.add)),
        if (hasPrism)
          row(
            'Prism',
            Rx.prism(rx.right.prism, rx.right.prismBase),
            Rx.prism(rx.left.prism, rx.left.prismBase),
          ),
        if (rx.pdRight != null || rx.pdLeft != null)
          row('PD', Rx.mm(rx.pdRight), Rx.mm(rx.pdLeft))
        else if (rx.pd != null)
          row('PD (both eyes)', Rx.mm(rx.pd), ''),
      ],
    );
  }
}
