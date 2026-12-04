#!/usr/bin/env python3
import os
import re
import sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "nvim/.config/nvim/colors/zed-onedark.lua")
OUT = os.path.join(ROOT, "bat/.config/bat/themes/zed-onedark.tmTheme")

RULES = [
    ("Comment", "comment, punctuation.definition.comment", "comment", "italic"),
    ("Doc comment", "comment.block.documentation, comment.line.documentation, comment.line.triple-slash", "doc", "italic"),

    ("Keyword", "keyword, keyword.control, storage, storage.type, storage.modifier", "keyword", ""),
    ("Import", "keyword.control.import, keyword.control.export, keyword.control.from, keyword.other.using, keyword.other.import, meta.preprocessor, keyword.control.directive", "preproc", ""),
    ("Operator", "keyword.operator, keyword.operator.new, keyword.operator.expression, keyword.operator.word, storage.type.function.arrow, keyword.control.as", "operator", ""),
    ("Type annotation", "keyword.operator.type.annotation, keyword.operator.optional", "punct", ""),

    ("Function", "entity.name.function, support.function, meta.function-call entity.name.function, variable.function, entity.name.method, meta.method-call entity.name.function", "func", ""),
    ("Constructor", "entity.name.function.constructor, meta.class.constructor entity.name.function", "func", ""),

    ("Variable", "variable, variable.other, variable.other.readwrite, variable.other.constant, variable.parameter, meta.definition.variable", "variable", ""),
    ("Builtin variable", "variable.language, variable.language.this, variable.language.self, variable.language.super, keyword.other.this, keyword.other.base", "var_sp", ""),
    ("Property", "variable.other.property, variable.other.object.property, variable.other.member, meta.object-literal.key, support.variable.property, entity.name.variable.property, variable.other.enummember, variable.object.property, meta.field.declaration variable.object.property", "property", ""),
    ("Imported name", "variable.other.readwrite.alias", "type_", ""),

    ("String", "string, string.quoted, string.template, punctuation.definition.string", "string_", ""),
    ("Escape", "constant.character.escape, constant.character.format", "str_esc", ""),
    ("Regexp", "string.regexp", "str_re", ""),

    ("Number", "constant.numeric, constant.language.boolean, constant.language.true, constant.language.false", "number", ""),
    ("Constant", "constant, constant.language, constant.language.null, constant.language.undefined, support.constant, variable.other.constant.screaming", "constant", ""),

    ("Type", "entity.name.type, entity.name.class, entity.name.struct, entity.name.enum, entity.name.interface, support.type, support.class, entity.other.inherited-class, storage.type.primitive, support.type.primitive, keyword.type, storage.type.cs, entity.name.type.alias", "type_", ""),
    ("Namespace", "entity.name.namespace, entity.name.type.namespace, entity.name.module, meta.namespace entity.name, support.module", "namespace", ""),

    ("Punctuation", "punctuation, punctuation.separator, punctuation.terminator, punctuation.accessor, meta.brace, punctuation.section, meta.delimiter", "punct", ""),
    ("Special punctuation", "punctuation.definition.template-expression, punctuation.definition.interpolation", "punct_sp", ""),
    ("JSX braces", "punctuation.section.embedded", "punct", ""),

    ("Attribute", "meta.attribute, entity.name.function.decorator, meta.decorator, punctuation.decorator, entity.other.attribute.cs, meta.annotation", "attr", ""),
    ("Label", "entity.name.label", "attr", ""),

    ("Tag", "entity.name.tag, support.class.component", "tag", ""),
    ("Tag attribute", "entity.other.attribute-name", "property", ""),
    ("Tag delimiter", "punctuation.definition.tag", "punct", ""),

    ("CSS property", "support.type.property-name, meta.property-name", "property", ""),
    ("CSS value", "support.constant.color, constant.other.color", "constant", ""),
    ("CSS keyword value", "support.constant.property-value", "fg", ""),
    ("CSS unit", "keyword.other.unit", "string_", ""),
    ("CSS selector", "entity.other.attribute-name.class.css, entity.other.attribute-name.id.css, entity.other.attribute-name.class, entity.other.attribute-name.id", "type_", ""),

    ("JSON key", "meta.mapping.key string.quoted.double, meta.mapping.key punctuation.definition.string", "property", ""),
    ("YAML key", "entity.name.tag.yaml, meta.mapping.key.yaml, string.unquoted.plain.out.yaml meta.mapping.key", "property", ""),
    ("YAML value", "string.unquoted.plain.out.yaml, string.unquoted.yaml", "string_", ""),

    ("Heading", "markup.heading, markup.heading entity.name, punctuation.definition.heading", "property", "bold"),
    ("Raw", "markup.raw, markup.inline.raw, markup.raw.block, markup.fenced_code", "string_", ""),
    ("Link", "markup.underline.link, meta.link.inline markup.underline.link", "func", "underline"),
    ("Link label", "meta.link.inline.description, meta.link.inline string.other.link, string.other.link.title, string.other.link.description", "func", "italic"),
    ("List marker", "punctuation.definition.list_item, punctuation.definition.list.begin, markup.list.numbered.bullet, markup.list.unnumbered.bullet", "property", ""),
    ("List body", "markup.list", "fg", ""),
    ("Quote", "markup.quote", "fg_muted", "italic"),
    ("Italic", "markup.italic", "fg", "italic"),
    ("Bold", "markup.bold", "fg", "bold"),
    ("Strikethrough", "markup.strikethrough", "fg", "strikethrough"),

    ("JS accessor", "keyword.operator.accessor", "punct", ""),
    ("JS module keyword", "keyword.operator.module", "keyword", ""),
    ("JS template quote", "keyword.other.template", "string_", ""),
    ("JS template braces", "keyword.other.substitution", "punct_sp", ""),
    ("JS object key", "constant.other.object.key, constant.other.object.key string.unquoted", "property", ""),
    ("JS constant", "variable.other.constant.js, variable.other.constant.jsx", "constant", ""),
    ("JS property", "variable.other.constant.property", "property", ""),
    ("JS global object", "support.type.object", "var_sp", ""),

    ("C# using path", "meta.path.cs, meta.path.cs variable", "type_", ""),
    ("C# attribute", "variable.annotation", "attr", ""),

    ("Invalid", "invalid, invalid.illegal", "d_error", ""),
]


def palette(text):
    return {m.group(1): m.group(2) for m in re.finditer(r'^local\s+(\w+)\s*=\s*"(#[0-9a-fA-F]{6})"', text, re.M)}


def entry(name, scope, color, style):
    s = "<key>foreground</key><string>%s</string>" % color
    if style:
        s += "<key>fontStyle</key><string>%s</string>" % style
    return (
        "\t\t<dict>\n"
        "\t\t\t<key>name</key><string>%s</string>\n"
        "\t\t\t<key>scope</key><string>%s</string>\n"
        "\t\t\t<key>settings</key><dict>%s</dict>\n"
        "\t\t</dict>\n" % (escape(name), escape(scope), s)
    )


def main():
    p = palette(open(SRC).read())
    missing = sorted({r[2] for r in RULES} - set(p))
    if missing:
        sys.exit("palette names not in %s: %s" % (SRC, ", ".join(missing)))
    body = (
        "\t\t<dict><key>settings</key><dict>"
        "<key>background</key><string>%s</string>"
        "<key>foreground</key><string>%s</string>"
        "<key>caret</key><string>%s</string>"
        "<key>selection</key><string>%s</string>"
        "<key>lineHighlight</key><string>%s</string>"
        "<key>gutterForeground</key><string>%s</string>"
        "</dict></dict>\n" % (p["bg"], p["fg"], p["fg"], p["bg_visual"], p["bg_panel"], p["ln"])
    )
    body += "".join(entry(n, s, p[c], st) for n, s, c, st in RULES)
    xml = (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
        '<plist version="1.0">\n<dict>\n'
        "\t<key>name</key><string>zed-onedark</string>\n"
        "\t<key>comment</key><string>Generated by tools/zed-onedark-tmtheme.py from nvim/.config/nvim/colors/zed-onedark.lua. Do not edit.</string>\n"
        "\t<key>settings</key>\n\t<array>\n%s\t</array>\n</dict>\n</plist>\n" % body
    )
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT, "w").write(xml)
    print(OUT)


main()
