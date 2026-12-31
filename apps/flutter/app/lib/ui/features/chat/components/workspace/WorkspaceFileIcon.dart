// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

// ── 办公与通用文本文档官方风格矢量图标 ───────────────────────────────────────

const String _kSvgDocWord = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M5 2h9.5L20 7.5V20a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2Z" fill="#185ABD"/>
<path d="M14.5 2v5.5H20" fill="#41A5EE"/>
<path d="M6.4 10.5h1.6l1.1 5 1.3-5h1.4l1.3 5 1.1-5h1.6l-1.9 7.2h-1.6l-1.2-4.6-1.2 4.6H8.3l-1.9-7.2Z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgDocWps = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2" y="2" width="20" height="20" rx="5" fill="#2F7CF6"/>
<path d="M5.5 8.5 8.5 16l3.5-5.5L15.5 16l3-7.5" stroke="#FFFFFF" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
''';

const String _kSvgDocPdf = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M5 2h9.5L20 7.5V20a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2Z" fill="#E2231A"/>
<path d="M14.5 2v5.5H20" fill="#F88B86"/>
<path d="M11.6 8.2c-.3 1.7-.9 3.6-1.9 5.3-1 1.7-2 2.9-2.8 3.2-.6.2-1-.2-.8-.8.2-.7 1.4-1.5 3.3-2.1 1.9-.6 4.2-.8 5.9-.5 1.1.2 1.6.7 1.4 1.3-.2.5-.9.7-1.8.4-1.2-.4-2.5-1.7-3.3-3.5-.6-1.3-.8-2.6-.6-3.3.1-.5.7-.5.6 0Z" stroke="#FFFFFF" stroke-width="1.35" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
''';

const String _kSvgDocExcel = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M5 2h9.5L20 7.5V20a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2Z" fill="#107C41"/>
<path d="M14.5 2v5.5H20" fill="#33C481"/>
<path d="M8.2 10.5h1.9l1.4 2.5 1.4-2.5h1.9l-2.3 3.6 2.4 3.6H13l-1.5-2.6-1.5 2.6H8.1l2.4-3.6-2.3-3.6Z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgDocPpt = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M5 2h9.5L20 7.5V20a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2Z" fill="#D24726"/>
<path d="M14.5 2v5.5H20" fill="#F29576"/>
<path d="M8.8 10.4h3.3c1.6 0 2.7.9 2.7 2.4s-1.1 2.4-2.7 2.4h-1.6v2.5H8.8v-7.3Zm1.7 1.4v2h1.4c.7 0 1.2-.4 1.2-1s-.5-1-1.2-1h-1.4Z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgDocOpenDocument = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M5 2h9.5L20 7.5V20a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2Z" fill="#0369A1"/>
<path d="M14.5 2v5.5H20" fill="#7DD3FC"/>
<path d="M7 11h10M7 14h10M7 17h6" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round"/>
</svg>
''';

const String _kSvgDocPages = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2" y="2" width="20" height="20" rx="5" fill="#F59E0B"/>
<path d="M15.8 7.2 16.8 8.2 9.8 15.2 7.5 16l.8-2.3 7.5-6.5Z" fill="#FFFFFF"/>
<path d="M7 17.8h10" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round"/>
</svg>
''';

const String _kSvgDocNumbers = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2" y="2" width="20" height="20" rx="5" fill="#16A34A"/>
<rect x="6.5" y="13" width="2.5" height="5" rx="0.8" fill="#FFFFFF"/>
<rect x="10.8" y="9.5" width="2.5" height="8.5" rx="0.8" fill="#FFFFFF"/>
<rect x="15" y="6.5" width="2.5" height="11.5" rx="0.8" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgDocKeynote = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2" y="2" width="20" height="20" rx="5" fill="#0EA5E9"/>
<path d="M6.5 8h11l-1 4.5h-9L6.5 8Z" fill="#FFFFFF"/>
<path d="M12 12.5V17M9 17h6" stroke="#FFFFFF" stroke-width="1.8" stroke-linecap="round"/>
</svg>
''';

const String _kSvgDocRtf = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M5 2h9.5L20 7.5V20a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2Z" fill="#4F46E5"/>
<path d="M14.5 2v5.5H20" fill="#A5B4FC"/>
<path d="M6.5 16.5v-5h2.2c.9 0 1.4.5 1.4 1.3s-.5 1.2-1.2 1.3l1.3 2.4H8.9l-1.1-2.2H7.6v2.2H6.5Zm4.7-5h3.5v1.1h-1.2v3.9h-1.2v-3.9h-1.1v-1.1Zm4.5 0h3v1.1h-1.8v1h1.5v1h-1.5v1.9h-1.2v-5Z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgDocTxt = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M5 2.5h9L19.5 8V20a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 20V4A1.5 1.5 0 0 1 5 2.5Z" fill="#F4F5F7" stroke="#64748B" stroke-width="1.5"/>
<path d="M14 2.5V8h5.5" stroke="#64748B" stroke-width="1.5" stroke-linejoin="round"/>
<path d="M7.5 11.5h9M7.5 14.5h9M7.5 17.5h5.5" stroke="#475569" stroke-width="1.5" stroke-linecap="round"/>
</svg>
''';

const String _kSvgDocLog = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2.5" y="3" width="19" height="18" rx="3" fill="#334155"/>
<path d="M10.5 8.5h7M10.5 12h7M10.5 15.5h5" stroke="#CBD5E1" stroke-width="1.6" stroke-linecap="round"/>
<circle cx="6.8" cy="8.5" r="1.2" fill="#38BDF8"/>
<circle cx="6.8" cy="12" r="1.2" fill="#4ADE80"/>
<circle cx="6.8" cy="15.5" r="1.2" fill="#FBBF24"/>
</svg>
''';

// ── Markdown、学术排印与电子书文档 ───────────────────────────────────────────

const String _kSvgLangMarkdown = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect width="21" height="15" x="1.5" y="4.5" rx="2.8" stroke="#4B8BF5" stroke-width="1.9"/>
<path d="M4.5 15V9l2.4 2.9L9.3 9v6M13.5 12h2.8M14.9 9.5v5.3m0 0-2-2m2 2 2-2" stroke="#4B8BF5" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
''';

const String _kSvgLangMdx = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect width="21" height="15" x="1.5" y="4.5" rx="2.8" fill="#F9AC00"/>
<path d="M4.5 14.8V9.2l2.1 2.7 2.1-2.7v5.6M11.5 9.4h1.4c1.3 0 2.2.9 2.2 2.6s-.9 2.6-2.2 2.6h-1.4V9.4Zm5.2.1 3 5.2m0-5.2-3 5.2" stroke="#18181B" stroke-width="1.55" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
''';

const String _kSvgDocTex = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2" y="3" width="20" height="18" rx="3.5" fill="#008080"/>
<path d="M5.2 9h4.6v1.2H8.1v4.8H6.9v-4.8H5.2V9Zm5.4 1.6h3.4v1.1h-2.2v1h1.9v1.1h-1.9v1.1h2.3V16h-3.5v-5.4Zm4.4-1.6h1.4l1.1 2.1L18.6 9H20l-1.8 3 1.9 3h-1.4l-1.2-2.2L16.3 15h-1.4l1.9-3-1.8-3Z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgDocAsciiDoc = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2" y="2" width="20" height="20" rx="4.5" fill="#E40046"/>
<path d="M12 6.5 7 17.5h2.2l1-2.3h3.6l1 2.3H17L12 6.5Zm-1 6.7 1-2.5 1 2.5h-2Z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgDocOrg = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<circle cx="12" cy="12" r="10" fill="#77AA99"/>
<path d="M8 16.5c.8-2.6 2-4.8 4.4-7.5l2.8-2-1.1 3.2c1.2.4 2.1 1.4 2.4 2.6-1.3-.3-2.5-.1-3.6.7-.9.7-1.4 1.8-1.5 3H8Z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgDocEpub = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M12 2.2 21.8 12 12 21.8 2.2 12 12 2.2Z" fill="#85B916"/>
<path d="M12 16.6 7.4 12 12 7.4l1.5 1.5L10.4 12l1.6 1.6 4.6-4.6L12 4.4 4.4 12 12 19.6l7.6-7.6-1.5-1.5-6.1 6.1Z" fill="#FFFFFF"/>
</svg>
''';

// ── 结构化数据与配置文档 ─────────────────────────────────────────────────────

const String _kSvgLangJson = '''
<svg viewBox="0 0 24 24" fill="none" stroke="#D97706" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" xmlns="http://www.w3.org/2000/svg">
<path d="M8.5 4.5c-1.7 0-2.5 1-2.5 2.4v2.6c0 1.2-.8 2.5-2 2.5 1.2 0 2 1.3 2 2.5v2.6c0 1.4.8 2.4 2.5 2.4"/>
<path d="M15.5 4.5c1.7 0 2.5 1 2.5 2.4v2.6c0 1.2.8 2.5 2 2.5-1.2 0-2 1.3-2 2.5v2.6c0 1.4-.8 2.4-2.5 2.4"/>
</svg>
''';

const String _kSvgLangYaml = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2" y="2" width="20" height="20" rx="4.5" fill="#CB171E"/>
<path d="M6.8 7.5 10.2 13v3.8h2V13l3.4-5.5h-2.2l-2.2 3.7L9 7.5H6.8Z" fill="#FFFFFF"/>
<circle cx="17.2" cy="15.7" r="1.2" fill="#FFFFFF"/>
<rect x="16.3" y="7.8" width="1.8" height="5.5" rx="0.9" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgLangToml = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M6.5 4.5H4v15h2.5M17.5 4.5H20v15h-2.5" stroke="#64748B" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M8.5 8h7M12 8v9" stroke="#9C4121" stroke-width="2.3" stroke-linecap="round"/>
</svg>
''';

const String _kSvgLangXml = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M8.5 7 3.5 12l5 5M15.5 7l5 5-5 5M13.6 5.5l-3.2 13" stroke="#E37933" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
''';

const String _kSvgDocCsv = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2.5" y="3.5" width="19" height="17" rx="3" fill="#16A34A"/>
<path d="M2.5 9h19M2.5 14.5h19M9 9v11.5M15 9v11.5" stroke="#FFFFFF" stroke-width="1.4"/>
</svg>
''';

const String _kSvgConfigIni = '''
<svg viewBox="0 0 24 24" fill="none" stroke="#64748B" stroke-width="1.9" stroke-linecap="round" xmlns="http://www.w3.org/2000/svg">
<circle cx="12" cy="12" r="3.2"/>
<path d="M12 2.5v2.3M12 19.2v2.3M4.8 4.8l1.6 1.6M17.6 17.6l1.6 1.6M2.5 12h2.3M19.2 12h2.3M4.8 19.2l1.6-1.6M17.6 6.4l1.6-1.6"/>
</svg>
''';

const String _kSvgConfigEnv = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2" y="2" width="20" height="20" rx="4.5" fill="#ECD53F"/>
<path d="M5.2 15v-1.3h1.3V15H5.2Zm2.3 0v-6h3.4v1.1H8.7v1.3h2v1.1h-2v1.4h2.3V15H7.5Zm4.4 0v-6h1.2l2 3.8V9h1.2v6h-1.1l-2.1-3.9V15h-1.2Zm5.6 0L16 9h1.3l.9 4.3L19.1 9h1.3l-1.6 6h-1.3Z" fill="#18181B"/>
</svg>
''';

const String _kSvgLangSql = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<ellipse cx="12" cy="6" rx="8" ry="3" fill="#336791"/>
<path d="M4 6v5.5c0 1.66 3.58 3 8 3s8-1.34 8-3V6" stroke="#336791" stroke-width="1.9"/>
<path d="M4 11.5V17c0 1.66 3.58 3 8 3s8-1.34 8-3v-5.5" stroke="#336791" stroke-width="1.9"/>
</svg>
''';

const String _kSvgLangGraphql = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<polygon points="12,3 20,7.5 20,16.5 12,21 4,16.5 4,7.5" stroke="#E10098" stroke-width="1.6"/>
<polygon points="12,3 20,16.5 4,16.5" stroke="#E10098" stroke-width="1.4"/>
<circle cx="12" cy="3" r="1.8" fill="#E10098"/>
<circle cx="20" cy="7.5" r="1.8" fill="#E10098"/>
<circle cx="20" cy="16.5" r="1.8" fill="#E10098"/>
<circle cx="12" cy="21" r="1.8" fill="#E10098"/>
<circle cx="4" cy="16.5" r="1.8" fill="#E10098"/>
<circle cx="4" cy="7.5" r="1.8" fill="#E10098"/>
</svg>
''';

const String _kSvgLangProto = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M4 7.5 12 3l8 4.5v9L12 21l-8-4.5v-9Z" fill="#4285F4" fill-opacity="0.16" stroke="#4285F4" stroke-width="1.7"/>
<path d="M12 3v18M4 7.5l8 4.5 8-4.5" stroke="#4285F4" stroke-width="1.5"/>
</svg>
''';

const String _kSvgLangGit = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="4.5" y="4.5" width="15" height="15" rx="3" transform="rotate(45 12 12)" fill="#F05032"/>
<circle cx="10.2" cy="9.2" r="1.5" fill="#FFFFFF"/>
<circle cx="10.2" cy="15.2" r="1.5" fill="#FFFFFF"/>
<circle cx="14.8" cy="12.2" r="1.5" fill="#FFFFFF"/>
<path d="M10.2 10.7v3M10.2 9.2l4.6 3" stroke="#FFFFFF" stroke-width="1.5"/>
</svg>
''';

const String _kSvgLangLock = '''
<svg viewBox="0 0 24 24" fill="none" stroke="#64748B" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" xmlns="http://www.w3.org/2000/svg">
<rect x="4" y="11" width="16" height="10" rx="2.5"/>
<path d="M8 11V7.5a4 4 0 0 1 8 0V11"/>
</svg>
''';

// ── 网页与前端开发文件 ───────────────────────────────────────────────────────

const String _kSvgLangHtml = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M4 3l1.5 16.5L12 21.5l6.5-2L20 3H4z" fill="#E34F26"/>
<path d="M12 4.5v15.2l5.1-1.5 1.2-13.7H12z" fill="#EF652A"/>
<path d="M12 7.8H8.2l.2 2.5h3.6V7.8zm0 5h-2.1l-.1-1.3H8.3l.3 3.6h3.4v-2.3zm0-5v2.5h3.4l-.3 3.5-3.1.8v2.4l5.3-1.5.6-7.7H12z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgLangCss = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M4 3l1.5 16.5L12 21.5l6.5-2L20 3H4z" fill="#1572B6"/>
<path d="M12 4.5v15.2l5.1-1.5 1.2-13.7H12z" fill="#33A9DC"/>
<path d="M12 7.8H8.2l.2 2.5h3.6V7.8zm0 5h-3.5l.3 3.6 3.2.9v-2.4l-1.4-.4-.1-1.7H12v-0zm0-5v2.5h3.4l-.3 3.5-3.1.8v2.4l5.3-1.5.6-7.7H12z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgLangJs = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect width="20" height="20" x="2" y="2" rx="4" fill="#F7DF1E"/>
<path d="M7.5 17.3c.9.6 1.9.9 3 .9 1.7 0 2.6-.8 2.6-2.4V9.3h-2.1v6.4c0 .6-.3.8-.8.8-.4 0-.7-.1-1.1-.3l-1.3.9Zm7.2-.2c.9.6 2 .9 3.2.9 2.1 0 3.3-1 3.3-2.6 0-1.5-.9-2.2-2.4-2.8-1-.4-1.5-.7-1.5-1.2 0-.5.4-.7 1.1-.7.7 0 1.4.2 2 .6l1-1.7c-.8-.5-1.8-.9-3-.9-2 0-3.2 1.1-3.2 2.6 0 1.4.9 2.2 2.3 2.8 1 .4 1.6.7 1.6 1.3 0 .5-.4.8-1.3.8-.8 0-1.7-.3-2.3-.7l-1.2 1.7Z" fill="#18181B"/>
</svg>
''';

const String _kSvgLangTs = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect width="20" height="20" x="2" y="2" rx="4" fill="#3178C6"/>
<path d="M11 9.5H5.5v2h1.9v6.2h2.1v-6.2H11v-2Zm3.5 4.4c.7.5 1.6.8 2.5.8.9 0 1.5-.4 1.5-.9 0-.5-.5-.8-1.6-1.3-1.6-.6-2.6-1.4-2.6-2.8 0-1.7 1.3-3 3.3-3 1.2 0 2.1.4 2.9.9l-.9 1.7c-.6-.5-1.3-.7-2-.7-.7 0-1.2.4-1.2.8 0 .5.4.8 1.6 1.2 1.8.7 2.7 1.5 2.7 3 0 1.8-1.3 3.1-3.5 3.1-1.5 0-2.6-.5-3.5-1.1l.9-1.7Z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgLangReact = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<circle cx="12" cy="12" r="2.2" fill="#00B4D8"/>
<ellipse cx="12" cy="12" rx="9.5" ry="3.8" stroke="#00B4D8" stroke-width="1.4"/>
<ellipse cx="12" cy="12" rx="9.5" ry="3.8" transform="rotate(60 12 12)" stroke="#00B4D8" stroke-width="1.4"/>
<ellipse cx="12" cy="12" rx="9.5" ry="3.8" transform="rotate(120 12 12)" stroke="#00B4D8" stroke-width="1.4"/>
</svg>
''';

const String _kSvgLangVue = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M2 4h4l6 10.4L18 4h4L12 21 2 4Z" fill="#41B883"/>
<path d="M6 4h3.6L12 8.2 14.4 4H18l-6 10.4L6 4Z" fill="#35495E"/>
</svg>
''';

// ── 主流编程语言与工程脚本 ───────────────────────────────────────────────────

const String _kSvgLangPython = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M11.91 2c-5.06 0-4.73 2.19-4.73 2.19l.01 2.27h4.81v.68H5.21S2 6.77 2 11.88s2.8 5 2.8 5h1.67v-2.33s-.09-2.8 2.76-2.8h4.74s2.66.04 2.66-2.6V4.6s.4-2.6-4.72-2.6zm-2.58 1.48a.86.86 0 1 1 0 1.72.86.86 0 0 1 0-1.72z" fill="#3776AB"/>
<path d="M12.09 22c5.06 0 4.73-2.19 4.73-2.19l-.01-2.27h-4.81v-.68h6.78s3.21.37 3.21-4.74-2.8-5-2.8-5h-1.67v2.33s.09 2.8-2.76 2.8H10.1s-2.66-.04-2.66 2.6V19.4s-.4 2.6 4.72 2.6zm2.58-1.48a.86.86 0 1 1 0-1.72.86.86 0 0 1 0 1.72z" fill="#FFD43B"/>
</svg>
''';

const String _kSvgLangRust = '''
<svg viewBox="0 0 24 24" fill="#CE422B" xmlns="http://www.w3.org/2000/svg">
<path d="M23.83 12c0-.29-.02-.57-.05-.84l-1.92-.32a9.98 9.98 0 0 0-.58-1.41l1.33-1.44a11.96 11.96 0 0 0-1.23-1.9l-1.84.66a9.97 9.97 0 0 0-1.08-1.08l.66-1.84a11.97 11.97 0 0 0-1.9-1.23l-1.44 1.33a10.03 10.03 0 0 0-1.41-.59l-.32-1.92A11.75 11.75 0 0 0 12 .17c-.29 0-.57.02-.84.05l-.32 1.92a9.98 9.98 0 0 0-1.41.58l-1.44-1.33a11.96 11.96 0 0 0-1.9 1.23l.66 1.84a9.98 9.98 0 0 0-1.08 1.08l-1.84-.66a11.97 11.97 0 0 0-1.23 1.9l1.33 1.44c-.23.45-.43.93-.59 1.41l-1.92.32a11.77 11.77 0 0 0-.05.85c0 .28.02.56.05.84l1.92.32c.16.49.36.96.59 1.41l-1.33 1.44a11.96 11.96 0 0 0 1.23 1.9l1.84-.66c.34.4.7.76 1.08 1.08l-.66 1.84a11.97 11.97 0 0 0 1.9 1.23l1.44-1.33c.45.23.93.43 1.41.59l.32 1.92c.28.03.56.05.84.05.29 0 .57-.02.84-.05l.32-1.92a10.02 10.02 0 0 0 1.41-.59l1.44 1.33a11.96 11.96 0 0 0 1.9-1.23l-.66-1.84a9.98 9.98 0 0 0 1.08-1.08l1.84.66a11.97 11.97 0 0 0 1.23-1.9l-1.33-1.44c.23-.45.43-.93.59-1.41l1.92-.32c.03-.28.05-.56.05-.84zm-11.83 6.64a6.64 6.64 0 1 1 0-13.28 6.64 6.64 0 0 1 0 13.28zm-2.02-9.61h2.24c1.17 0 1.91.56 1.91 1.48 0 .76-.48 1.28-1.24 1.43l1.43 2.7h-1.28l-1.28-2.48h-.6v2.48H9.98V9.03zm1.18 2.11h.96c.55 0 .9-.25.9-.66 0-.42-.35-.66-.9-.66h-.96v1.32z"/>
</svg>
''';

const String _kSvgLangC = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M12 2.5l8.23 4.75v9.5L12 21.5l-8.23-4.75v-9.5L12 2.5z" fill="#00599C"/>
<path d="M14.8 8.8a4.2 4.2 0 0 0-5.6 0 4 4 0 0 0 0 6.4 4.2 4.2 0 0 0 5.6 0" stroke="#FFFFFF" stroke-width="2.4" stroke-linecap="round"/>
</svg>
''';

const String _kSvgLangCpp = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M12 2.5l8.23 4.75v9.5L12 21.5l-8.23-4.75v-9.5L12 2.5z" fill="#004482"/>
<path d="M12 9.2a3.5 3.5 0 0 0-4.8 0 3.4 3.4 0 0 0 0 5.6 3.5 3.5 0 0 0 4.8 0" stroke="#FFFFFF" stroke-width="2.2" stroke-linecap="round"/>
<path d="M14 12h2.5M15.25 10.75v2.5M17.5 12h2.5M18.75 10.75v2.5" stroke="#659AD2" stroke-width="1.5" stroke-linecap="round"/>
</svg>
''';

const String _kSvgLangCSharp = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M12 2.5l8.23 4.75v9.5L12 21.5l-8.23-4.75v-9.5L12 2.5z" fill="#512BD4"/>
<path d="M11.8 9.2a3.5 3.5 0 0 0-4.8 0 3.4 3.4 0 0 0 0 5.6 3.5 3.5 0 0 0 4.8 0" stroke="#FFFFFF" stroke-width="2.1" stroke-linecap="round"/>
<path d="M14.6 9.8v4.4M17 9.8v4.4M13.6 11.2h4.4M13.6 12.8h4.4" stroke="#C4B5FD" stroke-width="1.3" stroke-linecap="round"/>
</svg>
''';

const String _kSvgLangDart = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M4.1 3.5L3 13.2l5.7 5.7 8.2-8.2L4.1 3.5z" fill="#0175C2"/>
<path d="M16.9 10.7l-8.2 8.2 2.1 2.1c1.2 1.2 3.1 1.2 4.3 0l5.8-5.8-4-4.5z" fill="#02569B"/>
<path d="M12.9 2.5c-1.2-1.2-3.1-1.2-4.3 0L3 8.1l1.1 5.1 12.8-2.5-4-8.2z" fill="#00B4AB"/>
<path d="M16.9 10.7l4 4.5 1.1-5.1-5.1-7.6-4 8.2 4 0z" fill="#29B6F6"/>
</svg>
''';

const String _kSvgLangGo = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect width="20" height="20" x="2" y="2" rx="5" fill="#00ADD8"/>
<path d="M10.8 12.3H8.3v1.8h4.5c-.4 2.3-2 3.6-4.5 3.6-2.9 0-5.1-2.1-5.1-5.4s2.2-5.4 5.1-5.4c1.8 0 3.1.8 3.9 1.8l-1.6 1.4c-.6-.7-1.3-1.2-2.3-1.2-1.7 0-3 1.4-3 3.4s1.3 3.4 3 3.4c1.2 0 2-.6 2.4-1.5H10.8v-1.9zm8.4-.3c0 3.3-2.3 5.7-5.5 5.7s-5.5-2.4-5.5-5.7 2.3-5.7 5.5-5.7 5.5 2.4 5.5 5.7zm-2.4 0c0-2-1.3-3.6-3.1-3.6s-3.1 1.6-3.1 3.6 1.3 3.6 3.1 3.6 3.1-1.6 3.1-3.6z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgLangJava = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M4.5 10.5h11v5.5a4 4 0 0 1-4 4h-3a4 4 0 0 1-4-4v-5.5Zm11 2h2a2 2 0 0 1 2 2 2 2 0 0 1-2 2h-2v-4Z" stroke="#EA2D2E" stroke-width="1.9" stroke-linecap="round"/>
<path d="M7.5 7c0-1.4 1-2.4 1-3.8M10.5 7c0-1.4 1-2.4 1-3.8M13.5 7c0-1.4 1-2.4 1-3.8" stroke="#5382A1" stroke-width="1.7" stroke-linecap="round"/>
</svg>
''';

const String _kSvgLangKotlin = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect width="20" height="20" x="2" y="2" rx="4" fill="#7F52FF"/>
<path d="M4.5 19.5 12 12 4.5 4.5v15ZM12 12l7.5 7.5H12V12Zm0 0 7.5-7.5H12V12Z" fill="#FFFFFF" fill-opacity="0.88"/>
</svg>
''';

const String _kSvgLangSwift = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect width="20" height="20" x="2" y="2" rx="5" fill="#F05138"/>
<path d="M18.8 17.2c-2.9 2-6.8 1.6-9.8-.8 3.9 1.3 8.1-.3 9.8-.8-2.2-1.5-4.2-3.7-4.9-6.4 1.7 1.3 3.8 1.9 6 1.3-1.8-2.4-4.6-4.7-8-5.4 3.9.8 7.3 3.3 9.1 6.7-.6-1.4-1.4-2.6-2.4-3.7 3 2.5 3.8 6.7.2 9.1Z" fill="#FFFFFF"/>
</svg>
''';

const String _kSvgLangShell = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect x="2" y="3.5" width="20" height="17" rx="3" fill="#29313B"/>
<path d="M6.5 9.5 10 12.5 6.5 15.5M11.8 15.5h5.2" stroke="#4ADE80" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
''';

const String _kSvgLangDocker = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M2.5 12.5h19c0 4.5-3.5 8-8 8-4 0-7.2-2.8-7.9-6.5l-3.1-1.5z" fill="#0db7ed"/>
<rect x="5" y="9" width="2.2" height="2.2" fill="#0db7ed"/>
<rect x="8" y="9" width="2.2" height="2.2" fill="#0db7ed"/>
<rect x="11" y="9" width="2.2" height="2.2" fill="#0db7ed"/>
<rect x="8" y="6" width="2.2" height="2.2" fill="#0db7ed"/>
<rect x="11" y="6" width="2.2" height="2.2" fill="#0db7ed"/>
<rect x="14" y="9" width="2.2" height="2.2" fill="#0db7ed"/>
</svg>
''';

const String _kSvgBrowserChrome = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<circle cx="12" cy="12" r="9.5" fill="#4285F4"/>
<path d="M12 2.5A9.5 9.5 0 0 1 20.5 8H12a4 4 0 0 0-3.5 2L5 4.5A9.5 9.5 0 0 1 12 2.5Z" fill="#EA4335"/>
<path d="M20.5 8a9.5 9.5 0 0 1-8.5 13.5l3.5-6A4 4 0 0 0 12 8h8.5Z" fill="#FBBC05"/>
<path d="M12 21.5A9.5 9.5 0 0 1 5 4.5l3.5 5.5a4 4 0 0 0 7 5.5l-3.5 6Z" fill="#34A853"/>
<circle cx="12" cy="12" r="4" fill="#FFFFFF"/>
<circle cx="12" cy="12" r="3" fill="#4285F4"/>
</svg>
''';

const String _kSvgLangDefault = '''
<svg viewBox="0 0 24 24" fill="none" stroke="#8B949E" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" xmlns="http://www.w3.org/2000/svg">
<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/>
<polyline points="14 2 14 8 20 8"/>
</svg>
''';

/// Returns the official Chrome-style browser vector icon for live web targets.
Widget buildWorkspaceBrowserIcon({double size = 14}) =>
    SvgPicture.string(_kSvgBrowserChrome, width: size, height: size);

/// Returns an official-style vector file icon shared by workspace, activity stream and diff views.
Widget buildWorkspaceFileIcon(String name, {double size = 14}) {
  final trimmed = name.trim();
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return buildWorkspaceBrowserIcon(size: size);
  }
  final normalized = trimmed.replaceAll('\\', '/');
  final baseName = normalized.contains('/')
      ? normalized.split('/').last
      : normalized;
  final lowerName = baseName.toLowerCase();
  final ext = lowerName.contains('.') ? lowerName.split('.').last : '';

  if (lowerName == '.env' || lowerName.startsWith('.env.')) {
    return SvgPicture.string(_kSvgConfigEnv, width: size, height: size);
  }
  if (lowerName == 'dockerfile' || lowerName.startsWith('dockerfile.')) {
    return SvgPicture.string(_kSvgLangDocker, width: size, height: size);
  }
  if (lowerName.startsWith('.git')) {
    return SvgPicture.string(_kSvgLangGit, width: size, height: size);
  }

  final svgString = switch (ext) {
    // 办公与通用文本文档
    'doc' || 'docx' => _kSvgDocWord,
    'wps' || 'wpt' => _kSvgDocWps,
    'pdf' => _kSvgDocPdf,
    'xls' || 'xlsx' => _kSvgDocExcel,
    'ppt' || 'pptx' => _kSvgDocPpt,
    'odt' || 'ods' || 'odp' => _kSvgDocOpenDocument,
    'pages' => _kSvgDocPages,
    'numbers' => _kSvgDocNumbers,
    'key' => _kSvgDocKeynote,
    'rtf' => _kSvgDocRtf,
    'txt' || 'text' => _kSvgDocTxt,
    'log' => _kSvgDocLog,
    // Markdown、学术与电子书
    'md' || 'markdown' => _kSvgLangMarkdown,
    'mdx' => _kSvgLangMdx,
    'tex' || 'latex' || 'bib' || 'sty' => _kSvgDocTex,
    'adoc' || 'asciidoc' || 'rst' => _kSvgDocAsciiDoc,
    'org' => _kSvgDocOrg,
    'epub' || 'mobi' || 'azw3' => _kSvgDocEpub,
    // 数据与配置
    'json' || 'jsonc' || 'jsonl' => _kSvgLangJson,
    'yaml' || 'yml' => _kSvgLangYaml,
    'toml' => _kSvgLangToml,
    'xml' || 'xhtml' || 'plist' || 'xsl' => _kSvgLangXml,
    'csv' || 'tsv' => _kSvgDocCsv,
    'ini' || 'conf' || 'cfg' || 'config' || 'properties' => _kSvgConfigIni,
    'sql' || 'sqlite' || 'db' => _kSvgLangSql,
    'graphql' || 'gql' => _kSvgLangGraphql,
    'proto' => _kSvgLangProto,
    'lock' => _kSvgLangLock,
    // 网页与前端
    'html' || 'htm' => _kSvgLangHtml,
    'css' || 'scss' || 'sass' || 'less' => _kSvgLangCss,
    'js' || 'mjs' || 'cjs' => _kSvgLangJs,
    'ts' || 'mts' || 'cts' => _kSvgLangTs,
    'jsx' || 'tsx' => _kSvgLangReact,
    'vue' => _kSvgLangVue,
    // 主流编程语言与脚本
    'c' || 'h' => _kSvgLangC,
    'cpp' || 'cc' || 'cxx' || 'hpp' || 'hxx' => _kSvgLangCpp,
    'cs' => _kSvgLangCSharp,
    'py' || 'pyw' || 'ipynb' => _kSvgLangPython,
    'rs' => _kSvgLangRust,
    'dart' => _kSvgLangDart,
    'go' => _kSvgLangGo,
    'java' || 'class' || 'jar' => _kSvgLangJava,
    'kt' || 'kts' => _kSvgLangKotlin,
    'swift' => _kSvgLangSwift,
    'sh' || 'bash' || 'zsh' || 'ps1' || 'bat' || 'cmd' => _kSvgLangShell,
    _ => null,
  };

  if (svgString != null) {
    return SvgPicture.string(svgString, width: size, height: size);
  }

  final (IconData, Color)? mediaIcon = switch (ext) {
    'png' ||
    'jpg' ||
    'jpeg' ||
    'gif' ||
    'webp' ||
    'svg' ||
    'ico' ||
    'bmp' ||
    'heic' ||
    'heif' ||
    'avif' => (OperitIcons.image_outlined, const Color(0xFFA78BCA)),
    'mp3' ||
    'wav' ||
    'ogg' ||
    'flac' ||
    'aac' ||
    'm4a' => (OperitIcons.audio_file_outlined, const Color(0xFFE1A1C4)),
    'mp4' ||
    'webm' ||
    'mov' ||
    'mkv' ||
    'avi' => (OperitIcons.video_file_outlined, const Color(0xFFE1A1C4)),
    'zip' ||
    'tar' ||
    'gz' ||
    'bz2' ||
    'xz' ||
    '7z' ||
    'rar' => (OperitIcons.folder_zip_outlined, const Color(0xFFE5C07B)),
    'ttf' ||
    'otf' ||
    'woff' ||
    'woff2' => (OperitIcons.font_download_outlined, const Color(0xFFA78BCA)),
    _ => null,
  };
  if (mediaIcon != null) {
    return Icon(mediaIcon.$1, color: mediaIcon.$2, size: size);
  }

  return SvgPicture.string(_kSvgLangDefault, width: size, height: size);
}
