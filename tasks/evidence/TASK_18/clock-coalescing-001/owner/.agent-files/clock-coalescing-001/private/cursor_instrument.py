"""Consumed-cursor source seams; preserve the reviewed clock and direct hooks."""
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / 'instrumentation'))
import instrument as base


def quse(sig, sml):
    sig, sml = base.quse(sig, sml)
    # Whole adapter seams now cover every QUse observer call. Keeping the
    # older callback wrappers too would add redundant clocks per callback.
    begin = sml.index('fun benchmark_mask f x =')
    end = sml.index('type passive_state =', begin)
    sml = sml[:begin] + sml[end:]
    sml = base.once(sml,
        '    val hooks = Option.map benchmark_observer (!observer)\n',
        '    val hooks = !observer\n')
    for name in ('source_setup', 'source_work', 'source_fallback'):
        sml = base.once(sml, 'fun ' + name + ' f x = f x\n',
            'fun ' + name + ' f x = benchmark_charge (fn () => f x)\n')
    return sig, sml


def generate(root):
    outputs = base.generate(root)
    outputs['quse.sig'], outputs['quse.sml'] = quse(
        (root / 'tools-poly/poly/quse.sig').read_text(),
        (root / 'tools-poly/poly/quse.sml').read_text())
    # These are common, uninstrumented parser sources. Both roles must use
    # the same factory and cursor implementation before QUse attaches hooks.
    for suffix in ('sig', 'sml'):
        name = 'HOLSource.' + suffix
        outputs[name] = (root / ('tools/parsing/' + name)).read_text()
    return outputs
