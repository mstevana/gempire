import sys
path, start, end, newf = sys.argv[1:5]
s = open(path, encoding='utf-8').read()
n = open(newf, encoding='utf-8').read()
i = s.index(start)
j = s.index(end, i)
s = s[:i] + n + s[j:]
open(path, 'w', encoding='utf-8', newline='\n').write(s)
print('ok', i, j)
