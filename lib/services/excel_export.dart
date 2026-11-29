import 'package:excel/excel.dart';

import '../models/game_record.dart';

/// 生成美化 xlsx：大标题合并行 + 蓝底白字表头 + 斑马纹数据行 +
/// 状态/评分着色 + 列宽适配。调用方写入文件后分享。
List<int> buildExcelBytes(List<GameRecord> records) {
  final excel = Excel.createExcel();
  excel.rename('Sheet1', '通关记录');
  final sheet = excel['通关记录'];

  const headers = [
    '序号',
    '游戏名',
    '状态',
    '开始日期',
    '通关日期',
    '历时(天)',
    '平台',
    '评分',
    '白金',
    '发售日期',
    '简介',
    '备注',
  ];
  final widths = [
    6.0, 26.0, 10.0, 11.0, 11.0, 9.0, 12.0, 11.0, 7.0, 14.0, 46.0, 20.0,
  ];
  const titleColor = '#1565C0';
  const headColor = '#1976D2';
  const stripeColor = '#EAF3FC';
  const starColor = '#F5A623';
  final statusHex = {
    GameStatus.playing: '#1976D2',
    GameStatus.completed: '#2E7D32',
    GameStatus.wishlist: '#EF6C00',
    GameStatus.abandoned: '#757575',
  };

  CellStyle fill(String hexColor, {bool bold = false}) => CellStyle(
        backgroundColorHex: ExcelColor.fromHexString(hexColor),
        fontColorHex: ExcelColor.white,
        bold: bold,
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      );

  // 第 0 行：大标题（合并 12 列）
  const titleText = '游戏通关记录';
  sheet.updateCell(
    CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
    TextCellValue('$titleText（共 ${records.length} 款）'),
    cellStyle: fill(titleColor, bold: true),
  );
  sheet.merge(
    CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
    CellIndex.indexByColumnRow(columnIndex: headers.length - 1, rowIndex: 0),
  );
  sheet.setRowHeight(0, 30);

  // 第 1 行：表头
  final headStyle = fill(headColor, bold: true);
  for (var c = 0; c < headers.length; c++) {
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 1),
      TextCellValue(headers[c]),
      cellStyle: headStyle,
    );
    sheet.setColumnWidth(c, widths[c]);
  }

  // 数据行（斑马纹）
  for (var i = 0; i < records.length; i++) {
    final r = records[i];
    final row = i + 2;
    final stripe = i.isEven
        ? ExcelColor.fromHexString(stripeColor)
        : ExcelColor.white;
    CellStyle base({HorizontalAlign align = HorizontalAlign.Left}) =>
        CellStyle(
          backgroundColorHex: stripe,
          verticalAlign: VerticalAlign.Center,
          horizontalAlign: align,
        );

    void put(int col, String text, {CellStyle? style}) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
        TextCellValue(text),
        cellStyle: style ?? base(),
      );
    }

    put(0, '${i + 1}', style: base(align: HorizontalAlign.Center));
    put(1, r.name);
    put(
      2,
      r.status.label,
      style: CellStyle(
        backgroundColorHex: stripe,
        fontColorHex: ExcelColor.fromHexString(statusHex[r.status]!),
        bold: true,
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      ),
    );
    put(3, r.startDateText, style: base(align: HorizontalAlign.Center));
    put(4, r.clearDateText, style: base(align: HorizontalAlign.Center));
    put(
      5,
      r.playDays?.toString() ?? '',
      style: base(align: HorizontalAlign.Center),
    );
    put(6, r.platform.trim());
    put(
      7,
      r.rating > 0 ? '★' * r.rating + '☆' * (5 - r.rating) : '',
      style: CellStyle(
        backgroundColorHex: stripe,
        fontColorHex: ExcelColor.fromHexString(starColor),
        horizontalAlign: HorizontalAlign.Center,
        verticalAlign: VerticalAlign.Center,
      ),
    );
    put(8, r.platinum ? '🏆' : '', style: base(align: HorizontalAlign.Center));
    put(9, r.releaseDateText, style: base(align: HorizontalAlign.Center));
    put(10, r.description.trim());
    put(11, r.note.trim());
  }

  return excel.encode() ?? <int>[];
}
