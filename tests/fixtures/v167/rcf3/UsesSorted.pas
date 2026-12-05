unit UsesSorted;

{ uses-not-alphabetical GOOD / NEAR-MISS: sorted case-insensitively; a comment starts a new run }

interface

uses
  system.Classes, System.SysUtils, Vcl.Forms, VclTee.Chart;

implementation

uses
  Zulu, // the comment ends the run
  Alpha;

end.