-- Backfill invitation_people, side, and normalized group_name.
-- Source: audited snapshot of the 85 real invitations.
-- Idempotent: safe to run more than once against the live database.

BEGIN;

DELETE FROM public.invitation_people
WHERE guest_id IN (
  SELECT id FROM public.guests
  WHERE name = 'ZZZ-RLS-TEST-DELETE-ME' OR group_name = 'rls-test'
);
DELETE FROM public.guests
WHERE name = 'ZZZ-RLS-TEST-DELETE-ME' OR group_name = 'rls-test';

CREATE TEMP TABLE backfill_invitations (
  invitation_name text PRIMARY KEY,
  side text,
  group_name text
) ON COMMIT DROP;

INSERT INTO backfill_invitations (invitation_name, side, group_name) VALUES
  ('Beto & Flor', 'ambos', 'Amigos de ambos'),
  ('Diego & Juana', 'ambos', 'Amigos de ambos'),
  ('Gonzalo & Fhara', 'ambos', 'Amigos de ambos'),
  ('Nicolas Ruberto', 'ambos', 'Amigos de ambos'),
  ('Phillip & Fridda', 'ambos', 'Amigos de ambos'),
  ('Lucas & Keren', 'mauricio', 'Amigos Mau'),
  ('Nacho & Jose', 'mauricio', 'Amigos Mau'),
  ('Gaston & Stefi', 'mauricio', 'Amigos Mau'),
  ('Cesar & Laura', 'mauricio', 'Mauricio''s Family'),
  ('Hugo Urteaga', 'mauricio', 'Mauricio''s Family'),
  ('Martin Urteaga', 'mauricio', 'Mauricio''s Family'),
  ('Nicolas Carver', 'mauricio', 'Mauricio''s Family'),
  ('Patricia & Ricardo', 'mauricio', 'Mauricio''s Family'),
  ('Santiago Kremer', 'mauricio', 'Mauricio''s Family'),
  ('Sonia Kremer', 'mauricio', 'Mauricio''s Family'),
  ('Analia & Hector', 'mauricio', 'Mauricio''s Family Friend'),
  ('Cristina & Ricardo', 'mauricio', 'Mauricio''s Family Friend'),
  ('Luis Emilio Kremer', 'mauricio', 'Mauricio''s Family Friend'),
  ('Martin Ruiz Diaz', 'mauricio', 'Mauricio''s Family Friend'),
  ('Carlos & Marinees', 'mauricio', 'Mauricio''s Friend'),
  ('Carlos Pachano', 'mauricio', 'Mauricio''s Friend'),
  ('Carolina Agosti', 'mauricio', 'Mauricio''s Friend'),
  ('Daniel Batistelli', 'mauricio', 'Mauricio''s Friend'),
  ('Eduardo & Guillermina', 'mauricio', 'Mauricio''s Friend'),
  ('Ezequiel Mezquita', 'mauricio', 'Mauricio''s Friend'),
  ('Federico & Gianina', 'mauricio', 'Mauricio''s Friend'),
  ('Francisco Diaz Rhein', 'mauricio', 'Mauricio''s Friend'),
  ('Gonzalo & Camila', 'mauricio', 'Mauricio''s Friend'),
  ('Ignacio & Luz', 'mauricio', 'Mauricio''s Friend'),
  ('Ignacio & Victoria', 'mauricio', 'Mauricio''s Friend'),
  ('Jackie Cainzos', 'mauricio', 'Mauricio''s Friend'),
  ('Joaquin Girod', 'mauricio', 'Mauricio''s Friend'),
  ('Joaquin Miotti', 'mauricio', 'Mauricio''s Friend'),
  ('Jose & Irene', 'mauricio', 'Mauricio''s Friend'),
  ('Leonardo Saqueta', 'mauricio', 'Mauricio''s Friend'),
  ('Magdalena & Nicolas', 'mauricio', 'Mauricio''s Friend'),
  ('Marcos Bazzana', 'mauricio', 'Mauricio''s Friend'),
  ('Mariangeles & Pablo', 'mauricio', 'Mauricio''s Friend'),
  ('Martin & Aneley', 'mauricio', 'Mauricio''s Friend'),
  ('Maximiliano & Andreina', 'mauricio', 'Mauricio''s Friend'),
  ('Nelson Trupiano', 'mauricio', 'Mauricio''s Friend'),
  ('Octavio Bidagain', 'mauricio', 'Mauricio''s Friend'),
  ('Pablo & Jesica', 'mauricio', 'Mauricio''s Friend'),
  ('Santiago Unigarro', 'mauricio', 'Mauricio''s Friend'),
  ('Alex & Adam', 'sara', 'Sara''s Family'),
  ('Cale & Michelle', 'sara', 'Sara''s Family'),
  ('Caroline Van Velkinburgh', 'sara', 'Sara''s Family'),
  ('Katy & Jeremy', 'sara', 'Sara''s Family'),
  ('Keith & Laura', 'sara', 'Sara''s Family'),
  ('Paul & Rhonda', 'sara', 'Sara''s Family'),
  ('Sandy Hurton', 'sara', 'Sara''s Family Friend'),
  ('Christine Frabreaga', 'sara', 'Sara''s Friends'),
  ('Darcy Angus', 'sara', 'Sara''s Friends'),
  ('Erika & Eduardo', 'sara', 'Sara''s Friends'),
  ('Frank Pobutkiewicz', 'sara', 'Sara''s Friends'),
  ('Isa Flores', 'sara', 'Sara''s Friends'),
  ('Kirsten & Rafael', 'sara', 'Sara''s Friends'),
  ('Morgan & Nick', 'sara', 'Sara''s Friends'),
  ('Nate Root', 'sara', 'Sara''s Friends'),
  ('Nathan & Viviana', 'sara', 'Sara''s Friends'),
  ('Pamela Montalvo', 'sara', 'Sara''s Friends'),
  ('Paola Gutiérrez', 'sara', 'Sara''s Friends'),
  ('Scott Gordon', 'sara', 'Sara''s Friends'),
  ('Sofia & Mehran', 'sara', 'Sara''s Friends'),
  ('Stephen & Maria', 'sara', 'Sara''s Friends'),
  ('Zoe & Ezra', 'sara', 'Sara''s Friends'),
  ('Beth Mabe', 'sara', 'Sara''s Friends'),
  ('Ishaqq Muhammad', 'sara', 'Sara''s Friends'),
  ('Tabitha & Mark Wells', 'sara', 'Sara''s Friends'),
  ('Andy & Belen', NULL, 'Amigos MBA'),
  ('Juan', NULL, 'Amigos MBA'),
  ('Ceci & Marcos', NULL, 'Amigos MBA'),
  ('Fran & Euge', NULL, 'Amigos MBA'),
  ('Gusti & Luz', NULL, 'Amigos MBA'),
  ('Jorge & Marianne', NULL, 'Amigos MBA'),
  ('Mariana Brin', NULL, 'Amigos MBA'),
  ('Ayelen Delgado', NULL, 'Amigos Mexico'),
  ('Juan Carlos', NULL, 'Amigos Tulsa'),
  ('Evelyn Salgado', NULL, 'Amigos MBA'),
  ('Cande Ruete', NULL, NULL),
  ('Chipi & Emma', NULL, NULL),
  ('Lane & Chris', NULL, NULL),
  ('Regi & Patricia', NULL, NULL),
  ('Enrique Pedro & Flavia', NULL, NULL),
  ('Janina Martinez', NULL, NULL);

UPDATE public.guests g
SET
  side = b.side,
  group_name = b.group_name,
  created_at = COALESCE(g.created_at, g.updated_at, NOW())
FROM backfill_invitations b
WHERE g.name = b.invitation_name;

CREATE TEMP TABLE backfill_people (
  invitation_name text NOT NULL,
  sort_order integer NOT NULL,
  full_name text NOT NULL,
  is_primary boolean NOT NULL,
  is_child boolean NOT NULL,
  PRIMARY KEY (invitation_name, sort_order)
) ON COMMIT DROP;

INSERT INTO backfill_people (invitation_name, sort_order, full_name, is_primary, is_child) VALUES
  ('Beto & Flor', 0, 'Beto', true, false),
  ('Beto & Flor', 1, 'Flor', false, false),
  ('Diego & Juana', 0, 'Diego', true, false),
  ('Diego & Juana', 1, 'Juana', false, false),
  ('Gonzalo & Fhara', 0, 'Gonzalo', true, false),
  ('Gonzalo & Fhara', 1, 'Fhara', false, false),
  ('Nicolas Ruberto', 0, 'Nicolas Ruberto', true, false),
  ('Phillip & Fridda', 0, 'Phillip', true, false),
  ('Phillip & Fridda', 1, 'Fridda', false, false),
  ('Lucas & Keren', 0, 'Lucas', true, false),
  ('Lucas & Keren', 1, 'Keren', false, false),
  ('Nacho & Jose', 0, 'Nacho', true, false),
  ('Nacho & Jose', 1, 'Jose', false, false),
  ('Gaston & Stefi', 0, 'Gaston', true, false),
  ('Gaston & Stefi', 1, 'Stefi', false, false),
  ('Cesar & Laura', 0, 'Cesar', true, false),
  ('Cesar & Laura', 1, 'Laura', false, false),
  ('Hugo Urteaga', 0, 'Hugo Urteaga', true, false),
  ('Martin Urteaga', 0, 'Martin Urteaga', true, false),
  ('Nicolas Carver', 0, 'Nicolas Carver', true, false),
  ('Patricia & Ricardo', 0, 'Patricia', true, false),
  ('Patricia & Ricardo', 1, 'Ricardo', false, false),
  ('Santiago Kremer', 0, 'Santiago Kremer', true, false),
  ('Sonia Kremer', 0, 'Sonia Kremer', true, false),
  ('Analia & Hector', 0, 'Analia', true, false),
  ('Analia & Hector', 1, 'Hector', false, false),
  ('Cristina & Ricardo', 0, 'Cristina', true, false),
  ('Cristina & Ricardo', 1, 'Ricardo', false, false),
  ('Luis Emilio Kremer', 0, 'Luis Emilio Kremer', true, false),
  ('Martin Ruiz Diaz', 0, 'Martin Ruiz Diaz', true, false),
  ('Carlos & Marinees', 0, 'Carlos', true, false),
  ('Carlos & Marinees', 1, 'Marinees', false, false),
  ('Carlos Pachano', 0, 'Carlos Pachano', true, false),
  ('Carolina Agosti', 0, 'Carolina Agosti', true, false),
  ('Daniel Batistelli', 0, 'Daniel Batistelli', true, false),
  ('Eduardo & Guillermina', 0, 'Eduardo', true, false),
  ('Eduardo & Guillermina', 1, 'Guillermina', false, false),
  ('Ezequiel Mezquita', 0, 'Ezequiel Mezquita', true, false),
  ('Federico & Gianina', 0, 'Federico', true, false),
  ('Federico & Gianina', 1, 'Gianina', false, false),
  ('Francisco Diaz Rhein', 0, 'Francisco Diaz Rhein', true, false),
  ('Gonzalo & Camila', 0, 'Gonzalo', true, false),
  ('Gonzalo & Camila', 1, 'Camila', false, false),
  ('Ignacio & Luz', 0, 'Ignacio', true, false),
  ('Ignacio & Luz', 1, 'Luz', false, false),
  ('Ignacio & Victoria', 0, 'Ignacio', true, false),
  ('Ignacio & Victoria', 1, 'Victoria', false, false),
  ('Jackie Cainzos', 0, 'Jackie Cainzos', true, false),
  ('Jackie Cainzos', 1, 'rafa a confirmar.', false, false),
  ('Joaquin Girod', 0, 'Joaquin Girod', true, false),
  ('Joaquin Miotti', 0, 'Joaquin Miotti', true, false),
  ('Jose & Irene', 0, 'Jose', true, false),
  ('Jose & Irene', 1, 'Irene', false, false),
  ('Leonardo Saqueta', 0, 'Leonardo Saqueta', true, false),
  ('Magdalena & Nicolas', 0, 'Magdalena', true, false),
  ('Magdalena & Nicolas', 1, 'Nicolas', false, false),
  ('Marcos Bazzana', 0, 'Marcos Bazzana', true, false),
  ('Mariangeles & Pablo', 0, 'Mariangeles', true, false),
  ('Mariangeles & Pablo', 1, 'Pablo', false, false),
  ('Mariangeles & Pablo', 2, 'Juan', false, true),
  ('Martin & Aneley', 0, 'Martin', true, false),
  ('Martin & Aneley', 1, 'Aneley', false, false),
  ('Maximiliano & Andreina', 0, 'Maximiliano', true, false),
  ('Maximiliano & Andreina', 1, 'Andreina', false, false),
  ('Nelson Trupiano', 0, 'Nelson Trupiano', true, false),
  ('Octavio Bidagain', 0, 'Octavio Bidagain', true, false),
  ('Pablo & Jesica', 0, 'Pablo', true, false),
  ('Pablo & Jesica', 1, 'Jesica', false, false),
  ('Santiago Unigarro', 0, 'Santiago Unigarro', true, false),
  ('Alex & Adam', 0, 'Alex', true, false),
  ('Alex & Adam', 1, 'Adam', false, false),
  ('Cale & Michelle', 0, 'Cale', true, false),
  ('Cale & Michelle', 1, 'Michelle', false, false),
  ('Cale & Michelle', 2, 'Rorey', false, true),
  ('Cale & Michelle', 3, 'Declan', false, true),
  ('Caroline Van Velkinburgh', 0, 'Caroline Van Velkinburgh', true, false),
  ('Katy & Jeremy', 0, 'Katy', true, false),
  ('Katy & Jeremy', 1, 'Jeremy', false, false),
  ('Katy & Jeremy', 2, 'Reed Mistretta', false, true),
  ('Katy & Jeremy', 3, 'Baye Mistretta', false, true),
  ('Keith & Laura', 0, 'Keith', true, false),
  ('Keith & Laura', 1, 'Laura', false, false),
  ('Paul & Rhonda', 0, 'Paul', true, false),
  ('Paul & Rhonda', 1, 'Rhonda', false, false),
  ('Sandy Hurton', 0, 'Sandy Hurton', true, false),
  ('Christine Frabreaga', 0, 'Christine Frabreaga', true, false),
  ('Darcy Angus', 0, 'Darcy Angus', true, false),
  ('Erika & Eduardo', 0, 'Erika', true, false),
  ('Erika & Eduardo', 1, 'Eduardo', false, false),
  ('Frank Pobutkiewicz', 0, 'Frank Pobutkiewicz', true, false),
  ('Isa Flores', 0, 'Isa Flores', true, false),
  ('Isa Flores', 1, 'Ale', false, false),
  ('Kirsten & Rafael', 0, 'Kirsten', true, false),
  ('Kirsten & Rafael', 1, 'Rafael', false, false),
  ('Morgan & Nick', 0, 'Morgan', true, false),
  ('Morgan & Nick', 1, 'Nick', false, false),
  ('Nate Root', 0, 'Nate Root', true, false),
  ('Nathan & Viviana', 0, 'Nathan', true, false),
  ('Nathan & Viviana', 1, 'Viviana', false, false),
  ('Pamela Montalvo', 0, 'Pamela Montalvo', true, false),
  ('Paola Gutiérrez', 0, 'Paola Gutiérrez', true, false),
  ('Paola Gutiérrez', 1, 'Jurgen Kettelssen', false, false),
  ('Scott Gordon', 0, 'Scott Gordon', true, false),
  ('Sofia & Mehran', 0, 'Sofia', true, false),
  ('Sofia & Mehran', 1, 'Mehran', false, false),
  ('Stephen & Maria', 0, 'Stephen', true, false),
  ('Stephen & Maria', 1, 'Maria', false, false),
  ('Zoe & Ezra', 0, 'Zoe', true, false),
  ('Zoe & Ezra', 1, 'Ezra', false, false),
  ('Zoe & Ezra', 2, 'Eli', false, true),
  ('Zoe & Ezra', 3, 'Diana', false, true),
  ('Beth Mabe', 0, 'Beth Mabe', true, false),
  ('Beth Mabe', 1, 'Jacek Adams', false, false),
  ('Ishaqq Muhammad', 0, 'Ishaqq Muhammad', true, false),
  ('Tabitha & Mark Wells', 0, 'Tabitha', true, false),
  ('Tabitha & Mark Wells', 1, 'Mark Wells', false, false),
  ('Andy & Belen', 0, 'Andy', true, false),
  ('Andy & Belen', 1, 'Belen', false, false),
  ('Juan', 0, 'Juan', true, false),
  ('Ceci & Marcos', 0, 'Ceci', true, false),
  ('Ceci & Marcos', 1, 'Marcos', false, false),
  ('Fran & Euge', 0, 'Fran', true, false),
  ('Fran & Euge', 1, 'Euge', false, false),
  ('Gusti & Luz', 0, 'Gusti', true, false),
  ('Gusti & Luz', 1, 'Luz', false, false),
  ('Jorge & Marianne', 0, 'Jorge', true, false),
  ('Jorge & Marianne', 1, 'Marianne', false, false),
  ('Mariana Brin', 0, 'Mariana Brin', true, false),
  ('Ayelen Delgado', 0, 'Ayelen Delgado', true, false),
  ('Juan Carlos', 0, 'Juan Carlos', true, false),
  ('Evelyn Salgado', 0, 'Evelyn Salgado', true, false),
  ('Evelyn Salgado', 1, 'Gene Becton', false, false),
  ('Cande Ruete', 0, 'Cande Ruete', true, false),
  ('Chipi & Emma', 0, 'Chipi', true, false),
  ('Chipi & Emma', 1, 'Emma', false, false),
  ('Lane & Chris', 0, 'Lane', true, false),
  ('Lane & Chris', 1, 'Chris', false, false),
  ('Regi & Patricia', 0, 'Regi', true, false),
  ('Regi & Patricia', 1, 'Patricia', false, false),
  ('Enrique Pedro & Flavia', 0, 'Enrique Pedro', true, false),
  ('Enrique Pedro & Flavia', 1, 'Flavia', false, false),
  ('Janina Martinez', 0, 'Janina Martinez', true, false);

-- Insert audited people only for invitations that do not yet have person rows.
-- This keeps the script idempotent and avoids clobbering later admin/RSVP edits.
INSERT INTO public.invitation_people (guest_id, full_name, is_primary, attending, is_child, sort_order)
SELECT g.id, p.full_name, p.is_primary, g.is_attending, p.is_child, p.sort_order
FROM backfill_people p
JOIN public.guests g ON g.name = p.invitation_name
WHERE NOT EXISTS (
  SELECT 1 FROM public.invitation_people existing
  WHERE existing.guest_id = g.id
);

-- Copy invitation-level RSVP onto people that still have no answer.
UPDATE public.invitation_people ip
SET attending = g.is_attending, updated_at = NOW()
FROM public.guests g
WHERE ip.guest_id = g.id
  AND ip.attending IS NULL
  AND g.is_attending IS NOT NULL;

UPDATE public.guests g SET is_attending = CASE
  WHEN EXISTS (SELECT 1 FROM public.invitation_people p WHERE p.guest_id = g.id AND p.attending IS TRUE) THEN TRUE
  WHEN EXISTS (SELECT 1 FROM public.invitation_people p WHERE p.guest_id = g.id AND p.attending IS NULL) THEN NULL
  WHEN EXISTS (SELECT 1 FROM public.invitation_people p WHERE p.guest_id = g.id) THEN FALSE
  ELSE g.is_attending
END;

COMMIT;
