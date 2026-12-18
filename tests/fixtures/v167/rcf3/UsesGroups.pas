unit UsesGroups;

{ uses-not-alphabetical groups (1.70.1 USESALPHA). Units are compared only inside one GROUP:
  - a blank line ends a group (as a comment or a directive already did);
  - a change of namespace root (Winapi / System / Vcl / own, or an undotted name) ends a group.
  NEAR-MISS: the interface clause is sorted inside each group although the groups are not in alphabetical order.
  HITS: line 20 (System.Classes after System.SysUtils, behind a Vcl unit) and line 25 (Charlie after Delta). }

interface

uses
  Winapi.Messages, Winapi.Windows,
  System.Classes, System.SysUtils,
  Vcl.Controls, Vcl.Forms,
  Alpha, Bravo;

implementation

uses
  Vcl.Forms, System.SysUtils, System.Classes,

  Zulu,

  Alpha,
  Delta, Charlie;

end.
