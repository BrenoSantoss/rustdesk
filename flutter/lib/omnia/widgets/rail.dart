// OMNIA: menu lateral da tela inicial (layout A).

import 'package:flutter/material.dart';
import 'package:flutter_hbb/omnia/palette.dart';

class OmniaRailItem {
  const OmniaRailItem(this.icon, this.label, {this.badge});

  final IconData icon;
  final String label;
  final String? badge;
}

class OmniaRail extends StatelessWidget {
  const OmniaRail({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    this.footer,
    this.compact = false,
  });

  final List<OmniaRailItem> items;
  final int selected;
  final ValueChanged<int> onSelect;
  final Widget? footer;

  /// Só os ícones, para janelas estreitas.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    return Container(
      width: compact ? 64 : 196,
      // Linha fina à direita: no claro o menu e o fundo são próximos.
      decoration: BoxDecoration(
        color: p.rail,
        border: Border(right: BorderSide(color: p.railLine)),
      ),
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
      // O menu tem cores próprias (claro no tema claro, grafite no escuro):
      // o que vier sem cor (rodapé) usa a do menu.
      child: DefaultTextStyle.merge(
        style: TextStyle(color: p.railText),
        child: IconTheme.merge(
          data: IconThemeData(color: p.railText),
          child: _column(p),
        ),
      ),
    );
  }

  Widget _column(OmniaPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++)
          _RailButton(
            item: items[i],
            selected: i == selected,
            compact: compact,
            onTap: () => onSelect(i),
          ),
        const Spacer(),
        if (footer != null)
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: p.railLine)),
            ),
            child: footer,
          ),
      ],
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.item,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final OmniaRailItem item;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = OmniaPalette.of(context);
    final fg = selected ? p.railTextOn : p.railText;
    Widget content = Row(
      mainAxisAlignment:
          compact ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        Icon(item.icon, size: 18, color: fg),
        if (!compact) ...[
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w500, color: fg),
            ),
          ),
          if (item.badge != null)
            Container(
              constraints: const BoxConstraints(minWidth: 20),
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.railAccent,
                // Pílula: canto = altura ÷ 2.
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(item.badge!,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.rail)),
            ),
        ],
      ],
    );
    content = Container(
      // Alvo mínimo de clique do guia (WCAG 2.5.5).
      height: OmniaUi.alvoMinimo,
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 10),
      decoration: BoxDecoration(
        color: selected ? p.railOn : Colors.transparent,
        borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
        border: selected
            ? Border(left: BorderSide(color: p.railAccent, width: 3))
            : null,
      ),
      child: content,
    );
    content = Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(OmniaUi.raioPequeno),
        onTap: onTap,
        child: content,
      ),
    );
    return compact ? Tooltip(message: item.label, child: content) : content;
  }
}
