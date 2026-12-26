import 'package:flutter/widgets.dart';

/// Whether [context] is inside an offstage subtree.
bool isOffstageContext(BuildContext context) {
  var hidden = false;
  context.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is Offstage && widget.offstage) {
      hidden = true;
      return false;
    }
    return true;
  });
  return hidden;
}
