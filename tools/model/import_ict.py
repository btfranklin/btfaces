"""Pack the published ICT Face Model Light from the source zip. Needs NumPy."""
from pathlib import Path
import sys
from zipfile import ZipFile
import numpy as np

def prepare(archive, output):
    output.mkdir()
    with ZipFile(archive) as source:
        name = next(n for n in source.namelist() if n.endswith('/FaceXModel/generic_neutral_mesh.obj'))
        prefix = name.rsplit('/', 1)[0] + '/'
        def read_vertices(path):
            raw = source.read(path).splitlines()
            data = np.fromstring(b' '.join(row[2:] for row in raw if row.startswith(b'v ')), dtype='<f4', sep=' ')
            assert data.size == 26719 * 3 and np.isfinite(data).all()
            return data
        base = read_vertices(name)
        with open(output / 'basis.bin','wb') as dest:
            base.tofile(dest)
            for i in range(100):
                (read_vertices(prefix + f'identity{i:03d}.obj') - base).tofile(dest)
        with open(output / 'faces.txt','w') as dest:
            for row in source.read(name).decode('ascii').splitlines():
                if row.startswith('usemtl '):
                    print('g',row.split()[1],file=dest)
                elif row.startswith('f '):
                    print('f', *(v.split('/')[0] for v in row.split()[1:]),file=dest)
        (output / 'ICT-LICENSE.txt').write_bytes(source.read(prefix.split('FaceXModel/')[0] + 'LICENSE'))
if __name__ == '__main__':
    prepare(sys.argv[1], Path(sys.argv[2]))
