{ python3Packages, fetchPypi }:

python3Packages.buildPythonApplication rec {
  pname = "goopdl";
  version = "2.0.5";
  pyproject = true;

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-ya71IlFnfBa72xB7a3sFFgC4qnW/8WCnkzwkgkI6y+E=";
  };

  build-system = with python3Packages; [ setuptools wheel ];
  dependencies = with python3Packages; [
    typer
    rich
    httpx
    socksio
    websocket-client
    keyring
  ];
}
