"""The Tideglass type, coast and optics. Four DMG shades, 0 = paper, 3 = ink."""

# Each pair is one row, five pixels wide. A small lower case for the maker's mark.
LETTERS = {
    " ":"00000000000000", "A":"0e11111f111111", "B":"1e11111e11111e",
    "C":"0f10101010100f", "D":"1e11111111111e", "E":"1f10101e10101f",
    "F":"1f10101e101010", "G":"0f10101311110e", "H":"1111111f111111",
    "I":"0e04040404040e", "J":"0702020202120c", "K":"11121418141211",
    "L":"1010101010101f", "M":"111b1515111111", "N":"11191915131311",
    "O":"0e11111111110e", "P":"1e11111e101010", "Q":"0e11111115120d",
    "R":"1e11111e141211", "S":"0f10100e01011e", "T":"1f040404040404",
    "U":"1111111111110e", "V":"111111110a0a04", "W":"1111111515150a",
    "X":"11110a040a1111", "Y":"11110a04040404", "Z":"1f01020408101f",
    "0":"0e11131519110e", "1":"040c040404040e", "2":"0e11010204081f",
    "3":"1e01010e01011e", "4":"02060a121f0202", "5":"1f10101e01011e",
    "6":"0708101e11110e", "7":"1f010204080808", "8":"0e11110e11110e",
    "9":"0e11110f01021c", "a":"00000e010f110f", "d":"01010f1111110f",
    "e":"00000e111f100e", "i":"04000c0404040e", "t":"00081e08080906",
    "h":"10101e11111111", "s":"00000f100e011e", "r":"00001619101010",
    "-":"0000001f000000", "/":"01010204081010", ".":"00000000000c0c",
    "*":"0004150e150400", ">":"00100804081000", "<":"00010204020100",
    "+":"0004041f040400", ":":"000c0c000c0c00", "!":"04040404040004",
}


class Picture:
    def __init__(self, w=160, h=144, shade=3):
        self.p = [[shade]*w for _ in range(h)]

    def dot(self, x, y, c):
        if 0 <= y < len(self.p) and 0 <= x < len(self.p[0]):
            self.p[y][x] = c

    def box(self, x, y, w, h, c):
        for row in range(y, y+h):
            for col in range(x, x+w):
                self.dot(col, row, c)

    def line(self, x, y, u, v, c):
        n = max(abs(u-x), abs(v-y), 1)
        for i in range(n+1):
            self.dot(x+(u-x)*i//n, y+(v-y)*i//n, c)

    def disk(self, x, y, r, c):
        for j in range(-r, r+1):
            for i in range(-r, r+1):
                if i*i+j*j <= r*r:
                    self.dot(x+i, y+j, c)

    def letter(self, x, y, char, c, scale=1):
        for j, row in enumerate(bytes.fromhex(LETTERS[char])):
            for i in range(5):
                if row & (16 >> i):
                    self.box(x+i*scale, y+j*scale, scale, scale, c)

    def text(self, row, text, col=None):
        if col is None:
            col = (20-len(text))//2
        assert col >= 0 and col+len(text) <= 20
        for i, char in enumerate(text):
            self.letter((col+i)*8+1, row*8, char, 0)

    def tile(self, x, y):
        return bytes(sum(((self.p[j][x+i] >> bit) & 1) << (7-i) for i in range(8))
                     for j in range(y, y+8) for bit in (0, 1))


def coast():
    s = Picture()
    # Dusk, a crescent, bright stars and the sweeping cone of the lantern.
    s.box(0, 32, 160, 40, 2)
    for x in range(160):
        for y in range(32, 36):
            if (x + y) % 2 == 0:
                s.dot(x, y, 3)
    s.disk(122, 39, 8, 0)
    s.disk(125, 36, 7, 2)
    for x, y in [(7, 26), (68, 40), (92, 30), (54, 51), (144, 41), (100, 45), (21, 36)]:
        s.dot(x, y, 0)
    for x in range(35, 160):
        h = (x-35)//11
        s.box(x, 45+h//3, 1, 2+h, 1)
        if x < 90:
            s.dot(x, 45+(x-35)//24, 0)
    for x, y, w in [(66, 60, 30), (71, 58, 9), (88, 62, 22), (1, 53, 21),
                    (139, 58, 21), (115, 60, 36), (54, 66, 39)]:
        s.box(x, y, w, 1, 1)
    for x in range(160):
        y = 72 - max(0, (x-115)//4 + (x//6 % 3))
        s.box(x, y, 1, 73-y, 3)
    # Sails across the bay.
    s.line(96, 68, 109, 68, 3)
    s.box(98, 69, 10, 2, 3)
    s.box(103, 55, 1, 14, 3)
    for j in range(10):
        s.box(102-j//2, 57+j, 1+j//2, 1, 0)
        s.box(104, 57+j, j//3, 1, 1)
    s.box(0, 72, 160, 24, 3)
    s.box(67, 72, 66, 1, 1)
    for x, y, w, c in [(58,75,21,2), (90,78,25,2), (118,75,9,0), (115,80,12,1),
                       (120,83,4,0), (111,87,18,2), (139,78,14,2), (70,83,14,2),
                       (43,88,19,2), (15,91,17,2), (73,91,11,1), (26,85,12,1)]:
        s.box(x, y, w, 1, c)
    # Headland and lighthouse with dark bands, a balcony and a lit window.
    for x in range(70):
        y = 69 + abs(x-29)//3 + (x//5)%3
        s.box(x, y, 1, 84-y, 3)
        if x % 13 < 9:
            s.box(x, y, 1, 2, 1)
    for j in range(23):
        x, w = 28-j//7, 10+2*(j//7)
        s.box(x-1, 50+j, w+2, 1, 3)
        if j not in (6, 7, 8, 16, 17, 18):
            s.box(x, 50+j, w, 1, 0)
            s.box(x, 50+j, w//3, 1, 1)
    s.box(33, 61, 2, 4, 3)
    s.box(31, 70, 4, 4, 3)
    s.box(28, 40, 10, 10, 3)
    s.box(30, 43, 7, 5, 0)
    s.box(31, 43, 1, 5, 1)
    s.box(25, 49, 16, 2, 3)
    s.box(25, 48, 16, 1, 0)
    for j in range(5):
        s.box(32-j, 37+j, 2+j*2, 1, 3)
    s.box(32, 33, 1, 5, 3)
    s.box(33, 34, 4, 2, 0)
    # Broad cut letters with a raised edge, reflected light and a dropped shadow.
    for i, ch in enumerate("TIDEGLASS"):
        x = 4 + i*17
        for dy, c in [(3, 2), (1, 1), (0, 0)]:
            s.letter(x, 5+dy, ch, c, 3)
    for row in s.p[22:26]:
        for x, shade in enumerate(row):
            if shade == 0:
                row[x] = 1
    # The maker's mark sits on the centre line between two small diamonds.
    for x in (10, 149):
        s.disk(x, 131, 2, 1)
        s.dot(x, 131, 0)
    return s


def cell(kind, mask=0):
    """A 16-pixel square. The low four bits are east, south, west, north."""
    s = Picture(16, 16)
    if kind == ".":
        s.box(5, 9, 2, 1, 2)
        s.box(7, 8, 2, 1, 2)
        s.box(9, 9, 2, 1, 2)
    if kind == "#":
        for x, y, w in [(0, 12, 13), (3, 8, 9), (5, 5, 6), (7, 3, 3), (10, 10, 5)]:
            s.box(x, y, w, 3, 2)
            s.box(x, y, w-2, 1, 1)
        s.box(2, 14, 10, 1, 3)
    if kind == "@":
        s.box(5, 1, 1, 3, 1)
        for j in range(4):
            s.box(5-j, 2+j, 2+2*j, 1, 1)
        s.box(3, 6, 6, 4, 0)
        s.box(1, 10, 10, 1, 1)
        s.box(3, 11, 6, 4, 0)
        s.box(3, 12, 6, 2, 2)
    if kind in "/\\<>":
        for i in range(2, 14):
            j = i if kind in "\\>" else 15-i
            s.box(i-1, j-1, 3, 3, 2)
        for i in range(2, 14):
            j = i if kind in "\\>" else 15-i
            s.box(i, j, 2, 1, 0)
        if kind in "<>":
            s.box(0, 0, 16, 16, 3)
            for i in range(2, 12):
                j = i if kind == ">" else 15-i
                for offset in (-2, 2):
                    s.box(i+1, j+offset, 2, 1, 0)
    for bit, (x, y, w, h) in enumerate([(7, 7, 9, 2), (7, 7, 2, 9), (0, 7, 9, 2), (7, 0, 2, 9)]):
        if mask & (1 << bit):
            s.box(x, y, w, h, 0)
    if kind == "o":
        s.disk(7, 7, 6, 1 if not mask else 0)
        s.disk(7, 7, 5, 3)
        if mask:
            s.disk(7, 7, 3, 0)
            for x, y in [(1, 1), (12, 1), (1, 12), (12, 12)]:
                s.box(x, y, 2, 2, 0)
        else:
            s.box(6, 6, 3, 3, 2)
    if kind == "+":
        for j in range(8):
            s.box(7-j, j, 2*j+2, 1, 1)
            s.box(7-j, 15-j, 2*j+2, 1, 0)
        s.disk(7, 7, 4, 3)
        s.box(4, 7, 8, 2, 0 if mask else 2)
        s.box(7, 4, 2, 8, 0 if mask else 2)
    return s


def rule(s, row):
    s.box(0, 8*row+3, 160, 1, 2)
    for x in (0, 152):
        s.box(x, 8*row+2, 8, 3, 1)
        s.box(x+3, 8*row+1, 2, 5, 1)


def screens():
    for win in (False, True):
        s = coast()
        if win:
            s.text(12, "ALL LIGHTS HOME")
            s.text(14, "*00/20    A CHART", 2)
        else:
            s.text(12, "START   SET SAIL")
            s.text(14, "B GUIDE   SEL MAP")
        for i, c in enumerate("Made With Astra"):
            s.letter(21+8*i, 128, c, 0)
        yield "Ending" if win else "Harbor", s
    s = Picture()
    s.text(0, "01", 0)
    s.text(0, "FIRST LIGHT", 3)
    s.disk(131, 3, 3, 1)
    s.disk(131, 3, 2, 3)
    s.text(0, "0/0", 17)
    s.text(1, "PAR 0      TURNS 000")
    # A quieter secondary line with a pixel of breathing room.
    s.p[8:16] = [[3]*160] + [[1 if p == 0 else p for p in row] for row in s.p[8:15]]
    rule(s, 2)
    rule(s, 15)
    s.text(16, "A TURN        B UNDO")
    s.text(17, "START GUIDE  SEL MAP")
    for row in s.p[136:144]:
        for x, shade in enumerate(row):
            if shade == 0:
                row[x] = 1
    for x in (3, 155):
        for y in range(24, 120, 8):
            s.box(x, y+3, 2, 2, 2)
    yield "Puzzle", s
    s = Picture()
    s.text(0, "SEA CHART")
    s.text(17, "* PAR    + CLEAR")
    rule(s, 1)
    for i in range(20):
        s.text(3+(i//5)*2, f"{i+1:02}", 1+4*(i%5))
    rule(s, 11)
    s.text(14, "PAR 0   BEST --", 2)
    s.text(16, "A SAIL   B TITLE")
    yield "Chart", s
    s = Picture()
    s.text(0, "BEAM GUIDE")
    rule(s, 1)
    for y, kind, label in [(2,"o","LIGHT EVERY RING"), (5,"/","A TURNS A MIRROR"),
                            (8,"+","SPLITS THE BEAM"), (11,">","TWINS TURN AS ONE")]:
        icon = cell(kind)
        for j, row in enumerate(icon.p):
            s.p[y*8+j][0:16] = row
        s.text(y, label, 3)
    s.text(3, "BEAM PASSES ON", 3)
    s.text(6, "DPAD PICKS ONE", 3)
    s.text(9, "IN THREE WAYS", 3)
    s.text(12, "B TO UNDO", 3)
    for y in (3, 6, 9, 12):
        start = 8*y
        for row in s.p[start:start+8]:
            for x in range(24, 160):
                if row[x] == 0:
                    row[x] = 1
    rule(s, 14)
    s.text(15, "START BACK")
    s.text(17, "A RETRY    SEL MAP")
    yield "Guide", s
