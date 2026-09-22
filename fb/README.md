# Flatbuffer Converter

- [Flatbuffer Converter](#flatbuffer-converter)
  - [Requirements](#requirements)
    - [Install dependencies (xxtea)](#install-dependencies-xxtea)
  - [Usage](#usage)
    - [Convert `.bin` → `.json`](#convert-bin--json)
    - [Convert `.json` → `.bin`](#convert-json--bin)
    - [Schema](#schema)
    - [Useful arguments](#useful-arguments)

## Requirements

- Download and install Python 3 from [python.org](https://www.python.org/downloads/)  (Linux users usually have it preinstalled).

### Install dependencies (xxtea)

```sh
pip install -r requirements.txt
```

## Usage

### Convert `.bin` → `.json`

```sh
python fb.py -j {binary_file}.bin
```

### Convert `.json` → `.bin`

```sh
python fb.py {json_file}.json
```

### Schema

To create/modify a schema, please use the provided schema files in `schema/` as a reference, they are somewhat self explanatory.

### Useful arguments

| Argument         | Description |
|------------------|-------------|
| -o {output_file} | Specify output file name (otherwise it will use the input file name with the appropriate extension wherever fb.py is located). e.g. `python fb.py -j {binary_file}.bin -o {output_file_with_extension}` |
| -s {schema_file} | Specify schema file (otherwise it will look for a schema with the same name as the input file inside `schema/`). e.g. `python fb.py -j {binary_file}.bin -s {schema_file}.schema` |

