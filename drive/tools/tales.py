"""What can be found on the maps made in the studio (life.py lays them out, finds.gd shows them): told so that they fit any valley. One after another, so that
none comes twice near by: kind, call (its letter in Morse), title, text, beams (timber) it gives."""
MAST = ('mast', '--', 'The relay mast', 'It lies where the wind left it. Its cable still holds.\n\nRaised again, it hears for the machine: every signal round here has its place on the map now.')
BOX = [
    'On its side, in chalk: FOR WHOEVER STAYS.\n\nIt is still full: 3 t of materials. V takes it up, if there is room on the back.',
    'Its doors were tied with a washing line, with a good knot. Somebody meant to come back for it.\n\nStill full: 3 t of materials. V takes it up, if there is room on the back.',
    'Somebody slept in its shade for a while: a flattened place in the grass, a cup.\n\nNothing was taken: 3 t of materials. V takes it up, if there is room on the back.',
    'The paper in its pocket names a village, the rain has washed out which.\n\nStill full: 3 t of materials. V takes it up, if there is room on the back.',
    'A bird has nested on the lock, year after year. The nest is empty now.\n\nStill full: 3 t of materials. V takes it up, if there is room on the back.']
TALES = [
    ('recorder', '-.-', 'A recorder by the gate', '"If this thing still works: the well is good, we boiled it and drank it all summer. The left-hand path floods in spring.\n\nThat is all. I only did not want somebody to have to find it out again."'),
    ('car', '.-', 'A car with its doors shut', 'Locked, and the key laid on the front wheel, where anybody would look.\n\nOn the seat a note: "Petrol for some 30 km. Bring it back if you can. If not, good road."'),
    ('tent', '-', 'A camp under the trees', 'Two tents, three cups. In a tin, a list of villages, each crossed out but one.\n\nBeside that one: "smoke seen, 12 October".'),
    ('truck', '-..', 'A lorry with beams', 'It carried a roof for somebody. The beams were cut to measure, and numbered.\n\nDry still, most of them: the timber is taken along.', 12.0),
    ('post', '.--.', "The postman's box", 'One card, written small to fit everything in.\n\n"We planted the plum trees after all. You will say it was foolish. Come and say it here."'),
    ('recorder', '-.-', 'The schoolmistress\'s tape', '"Attendance, the ninth of November. Four.\n\nWe did the rivers. I told them they go on by themselves, whoever is there to look. Ionuț asked where to. So we did the sea as well."'),
    ('car', '.-', 'A car on the wrong side', 'It faces the way nobody was going. In the boot: seed potatoes, a spade, a cot taken apart.\n\nSomebody was coming back.'),
    ('post', '.--.', 'A parcel never handed over', 'Wool socks, seven pairs, in seven sizes.\n\n"For all of you, I did not know who would still be at home."'),
    ('tent', '-', 'The surveyors\' camp', 'Stakes, a level, a map coloured in by hand.\n\nOn its edge: "According to the plan there is a road here. According to the cows there is not. We have gone with the cows."'),
    ('truck', '-..', 'The sawmill\'s lorry', 'On its door the sawmill\'s name, painted over twice.\n\nIts load lies as it was tied: beams, for houses that were to be mended. The timber is taken along.', 16.0),
    ('recorder', '-.-', 'The shepherd\'s recorder', 'Bells, for a long time. Then: "So that you know how many we are. Count them, if you have nothing better to do."\n\nSomeone counted. Scratched in the lid: 61.'),
    ('car', '.-', 'The doctor\'s car', 'A white coat on the hook, a bag without its bandages.\n\nThe last page of the calendar: nine visits. Eight are ticked.'),
    ('post', '.--.', 'Letters tied with string', 'All to the same house, all in the same hand. The newest says:\n\n"You need not answer. Only leave the gate open, so that I see it when I come over the hill."'),
    ('tent', '-', 'Somebody\'s last night out', 'One tent, its pegs in a straight line. A book left open, face down, as one leaves it for a minute.\n\nIt is a book on beekeeping. The chapter: "Winter".'),
    ('recorder', '-.-', 'The bell-ringer', '"I ring it at seven, as always. At first they answered from across the valley. Then only in good weather.\n\nI have turned the clapper round, it sounds farther so."'),
    ('truck', '-..', 'A lorry that waited', 'The driver slept in it for a while: a blanket, a radio without batteries, a row of stones on the bonnet, one for each day. Nineteen.\n\nThe beams are good. The timber is taken along.', 12.0),
    ('car', '.-', 'The wedding car', 'Ribbons, grey now. On the back seat a box of glasses, packed in newspaper.\n\nOnly one is broken.'),
    ('post', '.--.', 'The electricity bill', 'Nought units. Nought lei.\n\nBelow, in pencil, by the postman: "I still come by, if anyone asks."')]
