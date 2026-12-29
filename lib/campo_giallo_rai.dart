import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Casella gialla del calcolo RAI.
/// Se [soloNumeri] è vero, sul telefono compare la tastiera numerica.
class CampoGialloRai extends StatefulWidget {
  const CampoGialloRai({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hint,
    this.soloNumeri = true,
    this.centrato = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? hint;
  final bool soloNumeri;
  final bool centrato;

  @override
  State<CampoGialloRai> createState() => _CampoGialloRaiState();
}

class _CampoGialloRaiState extends State<CampoGialloRai> {
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _apriTastiera() {
    // Se il campo è già selezionato, Android a volte non riapre la tastiera.
    // La richiediamo di nuovo in modo esplicito.
    _focus.requestFocus();
    SystemChannels.textInput.invokeMethod('TextInput.show');

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.2,
        duration: const Duration(milliseconds: 180),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      focusNode: _focus,
      textAlign: widget.centrato ? TextAlign.center : TextAlign.start,
      onTap: _apriTastiera,
      keyboardType: widget.soloNumeri
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      textInputAction: TextInputAction.done,
      enableSuggestions: false,
      autocorrect: false,
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          widget.soloNumeri
              ? RegExp(r'[0-9,\.]')
              : RegExp(r'[0-9,\.\+\-\*\/xX×÷:() ]'),
        ),
      ],
      scrollPadding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        hintText: widget.hint,
        filled: true,
        fillColor: Colors.yellow,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(
          horizontal: widget.centrato ? 2 : 8,
          vertical: 8,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }
}
