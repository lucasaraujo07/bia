jest.mock('../../../config/database.js', () => jest.fn());

describe('initializeModels', () => {
  let getConfig;
  let initializeModels;

  beforeEach(() => {
    jest.resetModules();
    getConfig = require('../../../config/database.js');
    getConfig.mockReset();
    getConfig.mockResolvedValue({ dialect: 'postgres', logging: false });
    initializeModels = require('../../../api/models');
  });

  test('deve reutilizar a mesma instância do Sequelize entre chamadas', async () => {
    const primeira = await initializeModels();
    const segunda = await initializeModels();

    expect(primeira.Tarefas).toBeDefined();
    expect(segunda.sequelize).toBe(primeira.sequelize);
    expect(getConfig).toHaveBeenCalledTimes(1);
  });

  test('deve criar uma única instância em chamadas simultâneas', async () => {
    const resultados = await Promise.all(Array.from({ length: 50 }, () => initializeModels()));

    expect(new Set(resultados.map((r) => r.sequelize)).size).toBe(1);
    expect(getConfig).toHaveBeenCalledTimes(1);
  });

  test('deve tentar de novo depois de uma falha na inicialização', async () => {
    getConfig.mockRejectedValueOnce(new Error('config indisponível'));

    await expect(initializeModels()).rejects.toThrow('config indisponível');
    await expect(initializeModels()).resolves.toHaveProperty('Tarefas');
    expect(getConfig).toHaveBeenCalledTimes(2);
  });
});
