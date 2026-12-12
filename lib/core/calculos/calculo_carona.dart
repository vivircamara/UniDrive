// Motor central de cálculo de caronas 

class ResultadoCalculoCarona {
  const ResultadoCalculoCarona({
    required this.distanciaKm,
    required this.custoCombustivel,
    required this.custoDesgaste,
    required this.custoTotal,
    required this.valorPorPessoa,
    this.litrosConsumidos = 0,
    this.valorMinimoSugerido = 0,
  });

  final double distanciaKm;
  final double custoCombustivel;
  final double custoDesgaste;
  final double custoTotal;
  final double valorPorPessoa;

  // Combustível consumido na viagem, em litros.
  final double litrosConsumidos;

  // Menor valor que pode ser cobrado por passageiro.
  final double valorMinimoSugerido;

  //valor mínimo sugerido.
  double get valorMinimo => valorMinimoSugerido;
}

// Custo de desgaste por quilômetro rodado.
const double custoDesgastePorKm = 0.20;

// Preço de referência da gasolina 
///////////////////////////// procurar uma api para pegar o preço real do combustível
const double precoCombustivelPadraoUniDrive = 5.80;

// Calcula o custo de uma carona e o valor por passageiro.
ResultadoCalculoCarona calcularCaronaUniDrive({
  required double distanciaKm,
  required double precoCombustivel,
  required double consumoKmLitro,
  required int ocupantes,
}) {
  // proteger de entradas inválidas 
  final distancia = distanciaKm < 0 ? 0.0 : distanciaKm;
  final preco = precoCombustivel < 0 ? 0.0 : precoCombustivel;
  final consumo = consumoKmLitro <= 0 ? 0.0 : consumoKmLitro;

  final litrosConsumidos = consumo > 0 ? distancia / consumo : 0.0;
  final custoCombustivel = litrosConsumidos * preco;
  final custoDesgaste = distancia * custoDesgastePorKm;
  final custoTotal = custoCombustivel + custoDesgaste;
  final valorPorPessoa = ocupantes > 0 ? custoTotal / ocupantes : custoTotal;

  return ResultadoCalculoCarona(
    distanciaKm: distancia,
    custoCombustivel: custoCombustivel,
    custoDesgaste: custoDesgaste,
    custoTotal: custoTotal,
    valorPorPessoa: valorPorPessoa,
    litrosConsumidos: litrosConsumidos,
    valorMinimoSugerido: valorPorPessoa,
  );
}
