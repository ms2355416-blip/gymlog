import 'package:flutter_test/flutter_test.dart';
import 'package:gymlog/data.dart';
import 'package:gymlog/rig.dart';
import 'package:gymlog/store.dart';

const bones = {'sh': ['el', kUpperArm], 'el': ['wr', kForeArm], 'wr': ['hand', kHand], 'hip': ['kn', kThigh], 'kn': ['an', kShin]};

void main() {
  // كل تركيبة (حركة + معدة) موجودة فعلًا في المكتبة
  final combos = <String, Ex>{for (final e in EXS) '${e.pt}|${e.eq}|${e.n.contains('مائل')}|${e.n.contains('أمامي')}': e};

  test('الهيكل: أطوال العظام ثابتة، مفيش قفزات، والجسم فوق الأرض', () {
    for (final e in combos.values) {
      final r = Rig(e.pt, eq: e.eq, name: e.n);
      var prev = r.pose(0);
      for (var i = 1; i <= 60; i++) {
        final j = r.pose(i / 60);
        for (final n in ['L', 'R']) {
          for (final b in bones.entries) {
            final len = (j['${b.key}$n']! - j['${b.value[0]}$n']!).len;
            expect(len, closeTo(b.value[1] as double, .002), reason: '${e.n}: ${b.key}');
          }
        }
        for (final k in j.keys) {
          final q = j[k]!;
          expect(q.x.isFinite && q.y.isFinite && q.z.isFinite, true, reason: '${e.n}: $k');
          expect((q - prev[k]!).len, lessThan(.25), reason: '${e.n}: $k قفزة');
          expect(q.y, greaterThan(-.12), reason: '${e.n}: $k تحت الأرض');
        }
        prev = j;
      }
    }
  });

  test('حدود المفاصل محترمة', () {
    for (final pt in PT.keys) {
      final r = Rig(pt);
      for (var i = 0; i < 20; i++) {
        final p = r.params(i / 20);
        for (var k = 0; k < 12; k++) {
          expect(p[k], inInclusiveRange(kJointLimits[k][0], kJointLimits[k][1]), reason: pt);
        }
      }
    }
  });

  test('القدم ثابتة في السكوات والإيد ثابتة في الضغط', () {
    for (final pt in ['squat', 'hinge', 'pushup']) {
      final r = Rig(pt), part = pt == 'pushup' ? 'hand' : 'an';
      final a = r.pose(0), b = r.pose(.5);
      for (final n in ['L', 'R']) {
        expect((a['$part$n']! - b['$part$n']!).len, lessThan(.03), reason: pt);
      }
    }
  });

  test('المجسم كامل في كل لحظة', () {
    for (final e in combos.values) {
      final r = Rig(e.pt, eq: e.eq, name: e.n);
      final n = buildScene(r, 0).t.length;
      for (var i = 1; i < 6; i++) {
        final s = buildScene(r, i / 6);
        expect(s.t.length, n, reason: e.n);
        expect(s.v.every((q) => q.x.isFinite && q.y.isFinite && q.z.isFinite), true, reason: e.n);
      }
    }
  });
}
